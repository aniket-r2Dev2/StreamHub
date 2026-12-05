const DB_NAME = "watchvane-web";
const STORE = "favorites";

export function openFavorites(indexedDB = globalThis.indexedDB) {
  return new Promise((resolve, reject) => {
    if (!indexedDB) { reject(new Error("Local storage unavailable")); return; }
    const request = indexedDB.open(DB_NAME, 1);
    let abandoned = false;
    request.onupgradeneeded = () => { request.result.createObjectStore(STORE); };
    request.onerror = () => reject(request.error ?? new Error("Could not open favorites"));
    request.onblocked = () => { abandoned = true; reject(new Error("Close other tabs and reload")); };
    request.onsuccess = () => {
      const db = request.result;
      if (abandoned) { db.close(); return; }
      db.onversionchange = () => db.close();
      resolve(db);
    };
  });
}
export function readFavorites(db) {
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE, "readonly");
    const request = tx.objectStore(STORE).getAllKeys();
    tx.oncomplete = () => resolve(new Set(request.result.filter((key) => typeof key === "string")));
    tx.onabort = () => reject(tx.error ?? new Error("Could not read favorites"));
    tx.onerror = () => reject(tx.error ?? new Error("Could not read favorites"));
  });
}
export function setFavorite(db, id, selected) {
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE, "readwrite");
    const store = tx.objectStore(STORE);
    if (selected) store.put(true, id); else store.delete(id);
    tx.oncomplete = () => resolve();
    tx.onabort = () => reject(tx.error ?? new Error("Could not save favorite"));
    tx.onerror = () => reject(tx.error ?? new Error("Could not save favorite"));
  });
}
