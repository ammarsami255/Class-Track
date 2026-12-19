function deepClone(value) {
  if (value instanceof Date) return new Date(value.getTime());
  if (Array.isArray(value)) return value.map(deepClone);
  if (value && typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = deepClone(v);
    }
    return out;
  }
  return value;
}

class MemDocSnapshot {
  constructor(id, data, ref) {
    this.id = id;
    this.ref = ref;
    this._data = data ? deepClone(data) : null;
  }
  get exists() {
    return this._data !== null;
  }
  data() {
    return this._data ? deepClone(this._data) : undefined;
  }
}

class MemDocRef {
  constructor(db, collectionPath, id) {
    this._db = db;
    this._path = `${collectionPath}/${id}`;
    this.id = id;
  }
  async get() {
    return new MemDocSnapshot(this.id, this._db._docs.get(this._path) || null, this);
  }
  async set(data) {
    this._db._docs.set(this._path, deepClone(data));
  }
  async update(patch) {
    const current = this._db._docs.get(this._path);
    if (!current) throw new Error(`Doc missing: ${this._path}`);
    this._db._docs.set(this._path, { ...current, ...deepClone(patch) });
  }
}

class MemCollectionRef {
  constructor(db, collectionPath, filters = []) {
    this._db = db;
    this._path = collectionPath;
    this._filters = filters;
  }
  doc(id) {
    return new MemDocRef(this._db, this._path, id);
  }
  where(field, op, value) {
    return new MemCollectionRef(this._db, this._path, [
      ...this._filters,
      { field, op, value },
    ]);
  }
  async get() {
    const prefix = `${this._path}/`;
    const docs = [];
    for (const [fullPath, data] of this._db._docs.entries()) {
      if (!fullPath.startsWith(prefix)) continue;
      const rest = fullPath.slice(prefix.length);
      if (rest.includes('/')) continue;
      const match = this._filters.every(({ field, op, value }) => {
        if (op === '==') return data?.[field] === value;
        return false;
      });
      if (match) {
        docs.push(new MemDocSnapshot(rest, data, this.doc(rest)));
      }
    }
    return { docs, size: docs.length, empty: docs.length === 0 };
  }
}

export class IsolatedInMemoryFirestore {
  constructor() {
    this._docs = new Map();
  }
  collection(pathName) {
    return new MemCollectionRef(this, pathName);
  }
  async runTransaction(fn) {
    const pendingWrites = [];
    const tx = {
      get: async (ref) => ref.get(),
      set: (ref, data) => pendingWrites.push({ type: 'set', ref, data }),
      update: (ref, data) => pendingWrites.push({ type: 'update', ref, data }),
    };
    const result = await fn(tx);
    for (const write of pendingWrites) {
      if (write.type === 'set') await write.ref.set(write.data);
      if (write.type === 'update') await write.ref.update(write.data);
    }
    return result;
  }
}
