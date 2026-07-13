const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('cs2m', {
  listSaves: () => ipcRenderer.invoke('saves:list'),
  writeSave: (name, data) => ipcRenderer.invoke('saves:write', name, data),
  readSave: (name) => ipcRenderer.invoke('saves:read', name),
  deleteSave: (name) => ipcRenderer.invoke('saves:delete', name),
  isOnline: () => ipcRenderer.invoke('net:online'),
  quit: () => ipcRenderer.invoke('app:quit'),
});
