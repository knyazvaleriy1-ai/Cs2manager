/* CS2 Manager 2026 — Electron main process */
const { app, BrowserWindow, ipcMain, net } = require('electron');
const path = require('path');
const fs = require('fs');

// Saves live in a "saves" folder next to the game executable (portable build),
// falling back to userData when the folder is not writable (e.g. installed to Program Files).
function resolveSavesDir() {
  const candidates = [];
  if (app.isPackaged) {
    candidates.push(path.join(path.dirname(process.execPath), 'saves'));
    if (process.env.PORTABLE_EXECUTABLE_DIR) {
      candidates.unshift(path.join(process.env.PORTABLE_EXECUTABLE_DIR, 'saves'));
    }
  } else {
    candidates.push(path.join(app.getAppPath(), 'saves'));
  }
  candidates.push(path.join(app.getPath('userData'), 'saves'));
  for (const dir of candidates) {
    try {
      fs.mkdirSync(dir, { recursive: true });
      fs.accessSync(dir, fs.constants.W_OK);
      return dir;
    } catch (_) { /* try next */ }
  }
  return candidates[candidates.length - 1];
}

const SAVES_DIR = resolveSavesDir();

function sanitizeName(name) {
  return String(name).replace(/[^a-zA-Z0-9а-яА-ЯёЁ _\-\.]/g, '_').slice(0, 80);
}

ipcMain.handle('saves:list', () => {
  try {
    return fs.readdirSync(SAVES_DIR)
      .filter((f) => f.endsWith('.cs2save'))
      .map((f) => {
        const full = path.join(SAVES_DIR, f);
        const stat = fs.statSync(full);
        return { name: f.replace(/\.cs2save$/, ''), mtime: stat.mtimeMs, size: stat.size };
      })
      .sort((a, b) => b.mtime - a.mtime);
  } catch (_) {
    return [];
  }
});

ipcMain.handle('saves:write', (_e, name, data) => {
  const file = path.join(SAVES_DIR, sanitizeName(name) + '.cs2save');
  fs.writeFileSync(file, data, 'utf-8');
  return true;
});

ipcMain.handle('saves:read', (_e, name) => {
  const file = path.join(SAVES_DIR, sanitizeName(name) + '.cs2save');
  return fs.readFileSync(file, 'utf-8');
});

ipcMain.handle('saves:delete', (_e, name) => {
  const file = path.join(SAVES_DIR, sanitizeName(name) + '.cs2save');
  if (fs.existsSync(file)) fs.unlinkSync(file);
  return true;
});

ipcMain.handle('net:online', async () => {
  if (!net.isOnline()) return false;
  return await new Promise((resolve) => {
    const req = net.request({ method: 'HEAD', url: 'https://www.google.com/generate_204' });
    const timer = setTimeout(() => { try { req.abort(); } catch (_) {} resolve(false); }, 4000);
    req.on('response', () => { clearTimeout(timer); resolve(true); });
    req.on('error', () => { clearTimeout(timer); resolve(false); });
    req.end();
  });
});

ipcMain.handle('app:quit', () => app.quit());

function createWindow() {
  const win = new BrowserWindow({
    width: 1440,
    height: 860,
    minWidth: 1180,
    minHeight: 720,
    backgroundColor: '#0d0714',
    autoHideMenuBar: true,
    title: 'CS2 Manager 2026',
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
    },
  });

  if (!app.isPackaged && process.env.VITE_DEV_SERVER_URL) {
    win.loadURL(process.env.VITE_DEV_SERVER_URL);
  } else {
    win.loadFile(path.join(__dirname, '..', 'dist', 'index.html'));
  }
}

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
