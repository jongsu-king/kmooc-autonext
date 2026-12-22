// 페이지와 앱 사이의 통로. 페이지가 볼 수 없는 격리된 세계에서 돈다.
'use strict';
const { contextBridge, ipcRenderer } = require('electron');

// 자동 넘김 스크립트(autonext.js)도 앱이 이 격리된 세계에 넣으므로, 페이지에는 이 통로가 보이지 않는다.
window.kmoocAutoNextHost = {
  post: (json) => ipcRenderer.send('autonext', String(json))
};

// 영상 창의 "이어서 보시겠습니까?" 확인 창을 앱이 대신 그린다.
// 자동으로 넘어온 영상에서 자리에 없어도 멈추지 않게, 앱이 10초 뒤 "확인"을 누른다.
if (window.top === window && ipcRenderer.sendSync('is-viewer', location.href)) {
  contextBridge.executeInMainWorld({
    func: (ask) => { window.confirm = (message) => ask(message === undefined ? '' : String(message)); },
    args: [(message) => ipcRenderer.sendSync('confirm', message) === true]
  });
}
