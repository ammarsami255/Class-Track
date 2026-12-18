function deepClone(value) {
  if (value instanceof Date) {
    return new Date(value.getTime());
  }
  if (Array.isArray(value)) {
    return value.map(deepClone);
  }
  if (value && typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = deepClone(v);
    }
    return out;
  }
  return value;
}

class InMemoryDocSnapshot {
  constructor(id, rawData, ref) {
    this.id = id;
    this.ref = ref;
    this._data = rawData ? deepClone(rawData) : null;
  }

  get exists() {
    return this._data !== null;
  }

  data() {
    return this._data ? deepClone(this._data) : undefined;
  }
}

class InMemoryDocRef {
  constructor(db, fullPath, id) {
    this._db = db;
    this._path = fullPath;
    this.id = id;
  }

  collection(subCollectionName) {
    return new InMemoryCollectionRef(
      this._db,
      `${this._path}/${subCollectionName}`
    );
  }

  async get() {
    return this._db._getDoc(this._path, this);
  }

  async set(data) {
    this._db._setDoc(this._path, data);
  }

  async update(partialData) {
    this._db._updateDoc(this._path, partialData);
  }
}

class InMemoryQuery {
  constructor(db, collectionPath, filters = []) {
    this._db = db;
    this._collectionPath = collectionPath;
    this._filters = filters;
  }

  where(field, op, value) {
    return new InMemoryQuery(this._db, this._collectionPath, [
      ...this._filters,
      { field, op, value },
    ]);
  }

  async get() {
    const entries = this._db._listDirectChildren(this._collectionPath);
    const docs = [];
    for (const [id, data] of entries) {
      let match = true;
      for (const f of this._filters) {
        if (f.op === '==') {
          if (data[f.field] !== f.value) {
            match = false;
            break;
          }
        }
      }
      if (match) {
        const ref = new InMemoryDocRef(
          this._db,
          `${this._collectionPath}/${id}`,
          id
        );
        docs.push(new InMemoryDocSnapshot(id, data, ref));
      }
    }
    return { docs };
  }
}

class InMemoryCollectionRef extends InMemoryQuery {
  constructor(db, collectionPath) {
    super(db, collectionPath, []);
  }

  doc(docId) {
    return new InMemoryDocRef(
      this._db,
      `${this._collectionPath}/${docId}`,
      docId
    );
  }
}

/**
 * Deterministic single-threaded transactional Firestore test double supporting
 * optimistic concurrency checks for verifying multi-worker locking & idempotency.
 */
export class InMemoryFirestore {
  constructor() {
    this._store = new Map();
    this._versions = new Map();
    this._txQueue = Promise.resolve();
  }

  collection(name) {
    return new InMemoryCollectionRef(this, name);
  }

  seed(fullPath, data) {
    this._store.set(fullPath, deepClone(data));
    this._versions.set(fullPath, (this._versions.get(fullPath) || 0) + 1);
  }

  readRaw(fullPath) {
    const data = this._store.get(fullPath);
    return data ? deepClone(data) : null;
  }

  _getDoc(fullPath, ref) {
    const id = fullPath.split('/').pop();
    return new InMemoryDocSnapshot(id, this._store.get(fullPath) || null, ref);
  }

  _setDoc(fullPath, data) {
    this._store.set(fullPath, deepClone(data));
    this._versions.set(fullPath, (this._versions.get(fullPath) || 0) + 1);
  }

  _updateDoc(fullPath, partialData) {
    const existing = this._store.get(fullPath);
    if (!existing) {
      throw new Error(`Document "${fullPath}" does not exist for update.`);
    }
    this._store.set(fullPath, { ...existing, ...deepClone(partialData) });
    this._versions.set(fullPath, (this._versions.get(fullPath) || 0) + 1);
  }

  _listDirectChildren(collectionPath) {
    const prefix = `${collectionPath}/`;
    const results = [];
    for (const [key, val] of this._store.entries()) {
      if (!key.startsWith(prefix)) continue;
      const remainder = key.slice(prefix.length);
      if (!remainder.includes('/')) {
        results.push([remainder, val]);
      }
    }
    return results;
  }

  async runTransaction(fn) {
    // Serialize writes atomically while allowing async pre-reads for concurrency tests.
    const run = async () => {
      const stagedWrites = [];
      const readVersions = new Map();
      const tx = {
        get: async (ref) => {
          readVersions.set(ref._path, this._versions.get(ref._path) || 0);
          return this._getDoc(ref._path, ref);
        },
        set: (ref, data) => {
          stagedWrites.push({ type: 'set', path: ref._path, data });
        },
        update: (ref, data) => {
          stagedWrites.push({ type: 'update', path: ref._path, data });
        },
      };

      const result = await fn(tx);

      // Verify optimistic concurrency version didn't drift during await
      for (const [path, expectedVersion] of readVersions.entries()) {
        if ((this._versions.get(path) || 0) !== expectedVersion) {
          throw new Error(`Transaction contention conflict on ${path}`);
        }
      }

      for (const op of stagedWrites) {
        if (op.type === 'set') {
          this._setDoc(op.path, op.data);
        } else {
          this._updateDoc(op.path, op.data);
        }
      }
      return result;
    };

    const next = this._txQueue.then(run);
    this._txQueue = next.catch(() => {});
    return next;
  }
}
