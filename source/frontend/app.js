// Café Boreal — Panel Admin (vanilla JS)
const API = ''; // mismo origen (Nginx proxy → APIs)

// ---------- helpers ----------
async function api(path, opts = {}) {
  const r = await fetch(path, {
    headers: { 'Content-Type': 'application/json', ...(opts.headers || {}) },
    ...opts,
  });
  if (r.status === 204) return null;
  const txt = await r.text();
  const data = txt ? JSON.parse(txt) : null;
  if (!r.ok) throw new Error(data?.error || `HTTP ${r.status}`);
  return data;
}

function toast(msg, isErr = false) {
  const t = document.createElement('div');
  t.className = 'toast' + (isErr ? ' err' : '');
  t.textContent = msg;
  document.body.appendChild(t);
  requestAnimationFrame(() => t.classList.add('show'));
  setTimeout(() => { t.classList.remove('show'); setTimeout(() => t.remove(), 300); }, 2500);
}

function money(n) { return new Intl.NumberFormat('es-CR', { style: 'currency', currency: 'CRC' }).format(n); }
function esc(s) { return String(s ?? '').replace(/[<>&"']/g, c => ({ '<':'&lt;','>':'&gt;','&':'&amp;','"':'&quot;',"'":'&#39;' }[c])); }

function openModal(html) {
  document.getElementById('modal-body').innerHTML = html;
  document.getElementById('modal').hidden = false;
}
function closeModal() { document.getElementById('modal').hidden = true; }

// ---------- routing ----------
function showTab(name) {
  document.querySelectorAll('.tab').forEach(s => s.hidden = true);
  document.querySelectorAll('nav a').forEach(a => a.classList.remove('active'));
  const tab = document.getElementById('tab-' + name);
  const link = document.querySelector(`nav a[data-tab="${name}"]`);
  if (tab)  tab.hidden = false;
  if (link) link.classList.add('active');
  const loader = LOADERS[name];
  if (loader) loader().catch(e => toast(e.message, true));
}
window.addEventListener('hashchange', () => showTab((location.hash || '#productos').slice(1)));

// ---------- PRODUCTOS ----------
async function loadProductos() {
  const filtro = document.getElementById('filtro-productos').value.toLowerCase();
  const { items } = await api('/api/catalog?limit=200');
  const cont = document.getElementById('lista-productos');
  cont.innerHTML = '';
  items
    .filter(p => !filtro || p.nombre.toLowerCase().includes(filtro) || p.sku.toLowerCase().includes(filtro))
    .forEach(p => {
      const div = document.createElement('div');
      div.className = 'card';
      div.innerHTML = `
        <div class="sku">${esc(p.sku)}</div>
        <h3>${esc(p.nombre)}</h3>
        <div class="precio">${money(p.precio)}</div>
        <div class="stock">Stock: ${p.stock} · ${p.activo ? 'activo' : 'inactivo'}</div>
        <div class="actions">
          <button onclick="editProducto(${p.id})">Editar</button>
          <button class="danger" onclick="delProducto(${p.id})">Eliminar</button>
        </div>`;
      cont.appendChild(div);
    });
}
async function editProducto(id) {
  const p = id ? await api(`/api/catalog/${id}`) : {};
  openModal(`
    <h2>${id ? 'Editar' : 'Nuevo'} producto</h2>
    <form onsubmit="return saveProducto(event, ${id || 'null'})">
      <label>SKU <input name="sku" value="${esc(p.sku || '')}" ${id ? 'disabled' : 'required'}></label>
      <label>Nombre <input name="nombre" value="${esc(p.nombre || '')}" required></label>
      <label>Descripción <textarea name="descripcion" rows="2">${esc(p.descripcion || '')}</textarea></label>
      <label>Precio <input name="precio" type="number" step="0.01" value="${p.precio || 0}" required></label>
      <label>Stock <input name="stock" type="number" value="${p.stock || 0}"></label>
      <label>Imagen URL <input name="imagen_url" value="${esc(p.imagen_url || '')}"></label>
      <br><button class="primary" type="submit">Guardar</button>
    </form>`);
}
async function saveProducto(ev, id) {
  ev.preventDefault();
  const fd = new FormData(ev.target);
  const body = Object.fromEntries(fd.entries());
  body.precio = parseFloat(body.precio);
  body.stock  = parseInt(body.stock || 0, 10);
  try {
    if (id) { delete body.sku; await api(`/api/catalog/${id}`, { method: 'PUT',  body: JSON.stringify(body) }); }
    else    { await api('/api/catalog', { method: 'POST', body: JSON.stringify(body) }); }
    toast('Guardado'); closeModal(); loadProductos();
  } catch (e) { toast(e.message, true); }
  return false;
}
async function delProducto(id) {
  if (!confirm('¿Desactivar este producto?')) return;
  try { await api(`/api/catalog/${id}`, { method: 'DELETE' }); toast('Desactivado'); loadProductos(); }
  catch (e) { toast(e.message, true); }
}
document.addEventListener('DOMContentLoaded', () => {
  document.getElementById('btn-nuevo-producto').onclick = () => editProducto(null);
  document.getElementById('filtro-productos').oninput   = loadProductos;
  document.querySelector('nav').addEventListener('click', ev => {
    const t = ev.target.closest('a')?.dataset.tab;
    if (t) { setTimeout(() => showTab(t), 0); }
  });
  showTab((location.hash || '#productos').slice(1));
});

// ---------- PEDIDOS ----------
async function loadPedidos() {
  const estado = document.getElementById('filtro-estado').value;
  const { items } = await api('/api/orders' + (estado ? `?estado=${estado}` : ''));
  const tb = document.querySelector('#tabla-pedidos tbody');
  tb.innerHTML = '';
  items.forEach(o => {
    const tr = document.createElement('tr');
    tr.innerHTML = `
      <td>#${o.id}</td>
      <td>${esc(o.customer_nombre)}<br><small>${esc(o.customer_email)}</small></td>
      <td><span class="badge ${o.estado}">${o.estado}</span></td>
      <td>${money(o.total)}</td>
      <td>${new Date(o.created_at).toLocaleString('es-CR')}</td>
      <td><button onclick="viewPedido(${o.id})">Ver</button></td>`;
    tb.appendChild(tr);
  });
}
async function viewPedido(id) {
  const o = await api(`/api/orders/${id}`);
  const items = (o.items || []).map(it => `<li>${it.cantidad}× ${esc(it.producto)} @ ${money(it.precio_unitario)} = <b>${money(it.subtotal)}</b></li>`).join('');
  openModal(`
    <h2>Pedido #${o.id}</h2>
    <p><b>Cliente:</b> ${esc(o.customer_nombre)}<br><b>Estado:</b> <span class="badge ${o.estado}">${o.estado}</span></p>
    <ul>${items}</ul>
    <p><b>Total: ${money(o.total)}</b></p>
    <label>Cambiar estado:
      <select onchange="changeEstado(${o.id}, this.value)">
        ${['nuevo','pagado','enviado','entregado','cancelado'].map(e => `<option ${e===o.estado?'selected':''}>${e}</option>`).join('')}
      </select>
    </label>`);
}
async function changeEstado(id, estado) {
  try { await api(`/api/orders/${id}/estado`, { method: 'PATCH', body: JSON.stringify({ estado }) });
        toast('Estado actualizado'); closeModal(); loadPedidos(); }
  catch (e) { toast(e.message, true); }
}
async function newPedido() {
  const clientes  = (await api('/api/customers?limit=200')).items;
  const productos = (await api('/api/catalog?limit=200')).items;
  const optsCli = clientes.map(c => `<option value="${c.id}">${esc(c.nombre)} (${esc(c.email)})</option>`).join('');
  const optsPro = productos.map(p => `<option value="${p.id}" data-precio="${p.precio}">${esc(p.sku)} — ${esc(p.nombre)} (${money(p.precio)}, stock ${p.stock})</option>`).join('');
  openModal(`
    <h2>Nuevo pedido</h2>
    <label>Cliente <select id="np-cliente" required>${optsCli}</select></label>
    <div id="np-items">
      <div class="np-row">
        <select class="np-prod">${optsPro}</select>
        <input class="np-qty" type="number" value="1" min="1" style="width:70px">
      </div>
    </div>
    <button type="button" onclick="addRow()">+ ítem</button>
    <br><br><button class="primary" onclick="submitPedido()">Crear</button>`);
}
function addRow() {
  const first = document.querySelector('#np-items .np-row').cloneNode(true);
  first.querySelector('.np-qty').value = 1;
  document.getElementById('np-items').appendChild(first);
}
async function submitPedido() {
  const customer_id = parseInt(document.getElementById('np-cliente').value, 10);
  const items = [...document.querySelectorAll('#np-items .np-row')].map(r => ({
    product_id: parseInt(r.querySelector('.np-prod').value, 10),
    cantidad:   parseInt(r.querySelector('.np-qty').value, 10),
  })).filter(i => i.cantidad > 0);
  try { await api('/api/orders', { method: 'POST', body: JSON.stringify({ customer_id, items }) });
        toast('Pedido creado'); closeModal(); loadPedidos(); }
  catch (e) { toast(e.message, true); }
}
document.addEventListener('DOMContentLoaded', () => {
  document.getElementById('btn-nuevo-pedido').onclick = newPedido;
  document.getElementById('filtro-estado').onchange = loadPedidos;
});

// ---------- CLIENTES ----------
async function loadClientes() {
  const { items } = await api('/api/customers?limit=200');
  const tb = document.querySelector('#tabla-clientes tbody');
  tb.innerHTML = '';
  items.forEach(c => {
    const tr = document.createElement('tr');
    tr.innerHTML = `
      <td>#${c.id}</td>
      <td>${esc(c.nombre)}</td>
      <td>${esc(c.email)}</td>
      <td class="mono">${esc(c.identidad)}</td>
      <td>${esc(c.telefono || '')}</td>
      <td><button onclick="editCliente(${c.id})">Editar</button></td>`;
    tb.appendChild(tr);
  });
}
async function editCliente(id) {
  const c = id ? await api(`/api/customers/${id}`) : {};
  openModal(`
    <h2>${id ? 'Editar' : 'Nuevo'} cliente</h2>
    <form onsubmit="return saveCliente(event, ${id || 'null'})">
      <label>Nombre <input name="nombre" value="${esc(c.nombre || '')}" required></label>
      <label>Email  <input name="email"  type="email" value="${esc(c.email || '')}" required></label>
      <label>Identidad (cédula) <input name="identidad" value="${esc(c.identidad || '')}" ${id ? '' : 'required'}></label>
      <label>Teléfono <input name="telefono" value="${esc(c.telefono || '')}"></label>
      <label>Dirección <input name="direccion" value="${esc(c.direccion || '')}"></label>
      <br><button class="primary" type="submit">Guardar</button>
    </form>`);
}
async function saveCliente(ev, id) {
  ev.preventDefault();
  const body = Object.fromEntries(new FormData(ev.target).entries());
  try {
    if (id) { if (!body.identidad) delete body.identidad;
              await api(`/api/customers/${id}`, { method: 'PUT', body: JSON.stringify(body) }); }
    else    { await api('/api/customers', { method: 'POST', body: JSON.stringify(body) }); }
    toast('Guardado'); closeModal(); loadClientes();
  } catch (e) { toast(e.message, true); }
  return false;
}
document.addEventListener('DOMContentLoaded', () => {
  document.getElementById('btn-nuevo-cliente').onclick = () => editCliente(null);
});

// ---------- LEGADO ----------
async function loadLegado() {
  const [leg, cat] = await Promise.all([
    fetch('/legacy/inventory').then(r => r.json()),
    api('/api/catalog?limit=200'),
  ]);
  const catBySku = Object.fromEntries(cat.items.map(p => [p.sku, p]));
  const tb = document.querySelector('#tabla-legado tbody');
  tb.innerHTML = '';
  (leg.items || []).forEach(row => {
    const cs = catBySku[row.sku];
    const dcat  = cs ? cs.stock : '—';
    const delta = cs ? (row.existencias - cs.stock) : null;
    const dClass = delta === null ? '' : (delta > 0 ? 'delta-pos' : (delta < 0 ? 'delta-neg' : ''));
    const dText  = delta === null ? '—' : (delta > 0 ? `+${delta}` : `${delta}`);
    const tr = document.createElement('tr');
    tr.innerHTML = `<td class="mono">${esc(row.sku)}</td>
                    <td>${esc(row.nombre)}</td>
                    <td>${esc(row.ubicacion)}</td>
                    <td>${row.existencias}</td>
                    <td>${dcat}</td>
                    <td class="${dClass}">${dText}</td>`;
    tb.appendChild(tr);
  });
}

// ---------- LOADERS map ----------
const LOADERS = {
  productos: loadProductos,
  pedidos:   loadPedidos,
  clientes:  loadClientes,
  legado:    loadLegado,
  about:     async () => {},
};
