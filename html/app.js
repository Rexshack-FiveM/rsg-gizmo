// The panel next to the gizmo: mode, whether the prop may stand here, numbers and keys. It never takes the cursor.
const view = document.getElementById('view')
const el = {} // the parts that change
let labels = {}

function h(tag, props, ...kids) {
  const node = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (k === 'class') node.className = v
    else node.setAttribute(k, v)
  }
  for (const kid of kids.flat(Infinity)) if (kid) node.append(kid)
  return node
}

const NS = 'http://www.w3.org/2000/svg'
function icon(d) {
  const root = document.createElementNS(NS, 'svg'), path = document.createElementNS(NS, 'path')
  root.setAttribute('viewBox', '0 0 24 24')
  root.setAttribute('aria-hidden', 'true')
  path.setAttribute('d', d)
  root.append(path)
  return root
}
const CHECK = 'M4 12l6 6L20 6', CROSS = 'M6 6l12 12M18 6L6 18'
const t = (key) => labels[key] ?? key

function number(id) {
  el[id] = h('b')
  return h('div', { class: 'row' }, h('span', {}, t(id)), el[id])
}

function build(d) {
  labels = d.labels
  // [name of the key, what it does, only in this mode]
  const key = (name) => d.keys[name] || t('key_' + name)
  const rows = [
    [key('confirm'), 'do_confirm'], [key('cancel'), 'do_cancel'], [key('mode'), 'do_mode'],
    [key('wheel'), 'do_turn', 'free'], [key('wheel'), 'do_height', 'fine'], [key('move'), 'do_turn', 'free'], [key('move'), 'do_move', 'fine'],
    [key('rotate'), 'do_rotate'], d.tilting && [key('roll'), 'do_roll'], [key('precise'), 'do_precise'],
    [key('ground'), 'do_ground', d.tilting ? undefined : 'fine'], d.tilting && [key('reset'), 'do_reset'], [key('snap'), 'do_snap'],
    [key('undo'), 'do_undo'], [key('redo'), 'do_redo'],
  ].filter(Boolean)
  el.free = h('span', {}, t('mode_free'))
  el.fine = h('span', {}, t('mode_fine'))
  el.hint = h('p', { class: 'hint' })
  el.state = h('div', { role: 'status' })
  el.dot = h('i', { class: 'dot' })
  el.rows = rows.map(([name, text, only]) => ({ only, node: h('div', { class: 'row' }, h('span', {}, t(text)), h('kbd', {}, name)) }))
  view.replaceChildren(el.dot, h('section', { class: 'panel' }, h('h1', {}, d.title || t('title')),
    h('div', { class: 'modes' }, el.free, el.fine), el.hint, el.state,
    h('div', { class: 'numbers' }, number('position'), number('rotation'), number('snapping')),
    el.rows.map((r) => r.node)))
}

function update(d) {
  for (const mode of ['free', 'fine']) el[mode].className = d.mode === mode ? 'on' : ''
  el.hint.textContent = t('hint_' + d.mode)
  el.dot.hidden = d.mode !== 'free'
  el.state.className = d.reason ? 'state bad' : 'state'
  el.state.replaceChildren(icon(d.reason ? CROSS : CHECK), d.reason || t('fits'))
  el.position.textContent = [d.x, d.y, d.z].map((n) => n.toFixed(2)).join(', ')
  el.rotation.textContent = [d.pitch, d.roll, d.yaw].map((n) => n.toFixed(1) + '°').join(', ')
  el.snapping.textContent = t(d.snap ? 'on' : 'off')
  for (const r of el.rows) r.node.hidden = !!r.only && r.only !== d.mode
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'show') { build(data); view.hidden = false }
  if (data.action === 'update' && el.state) update(data)
  if (data.action === 'hidden') view.hidden = data.on
  if (data.action === 'hide') { view.hidden = true; view.replaceChildren(); el.state = null }
})
