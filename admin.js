(() => {
  const open = document.createElement('button');
  open.textContent = 'Admin';
  open.style.cssText = 'position:fixed;right:8px;bottom:70px;z-index:20';
  open.onclick = async () => {
    const code = prompt('Admin-Code:');
    if (!code) return;
    const { data, error } = await db.rpc('admin_list', { code });
    if (error) return alert('Kein Zugriff: ' + error.message);
    const box = document.createElement('div');
    box.style.cssText = 'position:fixed;inset:0;overflow:auto;background:#0f172a;padding:16px;z-index:30';
    const close = document.createElement('button');
    close.textContent = 'Schließen';
    close.onclick = () => box.remove();
    const list = document.createElement('ul');
    for (const user of data) {
      const li = document.createElement('li');
      li.textContent = user.name + ': ' + user.contacts;
      list.append(li);
    }
    box.append(close, list);
    document.body.append(box);
  };
  document.body.append(open);
})();
