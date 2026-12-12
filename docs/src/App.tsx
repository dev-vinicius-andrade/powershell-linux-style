import { useEffect, useRef, useState } from 'react'
import { COMMANDS } from './content'

const CATEGORIES = ['File viewing', 'Text processing', 'File ops', 'System', 'Network', 'Archive'] as const

type Line = { kind: 'cmd' | 'out'; text: string }

/* Looping demo scenarios — real module behavior, typed live. */
const DEMO: Line[][] = [
  [
    { kind: 'cmd', text: 'ls -la' },
    { kind: 'out', text: 'drwxr-xr-x  4 root root 4096 Dec 06 22:47 .' },
    { kind: 'out', text: 'drwxr-xr-x 12 root root 4096 Dec 05 09:12 ..' },
    { kind: 'out', text: '-rw-r--r--  1 root root  489 Dec 05 23:01 profile.ps1' },
    { kind: 'out', text: '-rw-r--r--  1 root root 1.2K Dec 06 22:47 deploy.ps1' },
  ],
  [
    { kind: 'cmd', text: 'grep -rn "TODO" ./src' },
    { kind: 'out', text: './src/commands/sed.ps1:41:  # TODO: in-place editing' },
    { kind: 'out', text: './src/commands/awk.ps1:87:  # TODO: printf formats' },
    { kind: 'out', text: './src/helpers/flags.ps1:12:  # TODO: cache flag map' },
  ],
  [
    { kind: 'cmd', text: 'tail -f app.log' },
    { kind: 'out', text: '[12:01:33] request GET /health 200 3ms' },
    { kind: 'out', text: '[12:01:34] request GET /health 200 2ms' },
    { kind: 'out', text: '[12:01:35] request GET /api/users 200 11ms' },
  ],
  [
    { kind: 'cmd', text: 'cat *.log | grep -i error | sort -u | head -n 20' },
    { kind: 'out', text: 'ERROR auth: token expired (3 hits)' },
    { kind: 'out', text: 'ERROR db: connection timeout (1 hit)' },
  ],
  [
    { kind: 'cmd', text: 'find . -name "*.ps1" | wc -l' },
    { kind: 'out', text: '42' },
  ],
]

const GALLERY: { cat: string; lines: string[] }[] = [
  {
    cat: 'File viewing',
    lines: [
      '$ cat -n profile.ps1',
      '  1  $env:PSModulePath += ";$HOME/mods"',
      '  2  Set-Alias ll ls -la',
      '$ tail -f app.log',
      '[12:01:33] request GET /health 200 3ms',
    ],
  },
  {
    cat: 'Text processing',
    lines: [
      '$ cat *.log | grep -i error | sort -u | head -n 20',
      '$ wc -l *.ps1',
      ' 41 deploy.ps1',
      ' 87 test.ps1',
      '128 total',
    ],
  },
  {
    cat: 'File ops',
    lines: [
      '$ find . -name "*.log" -maxdepth 2',
      './logs/app.log',
      './logs/error.log',
      '$ du -sh .',
      '1.4G	.',
    ],
  },
  {
    cat: 'System',
    lines: [
      '$ which pwsh',
      '/usr/local/bin/pwsh',
      '$ env | grep PATH',
      'PATH=/usr/local/bin:/usr/bin',
    ],
  },
  {
    cat: 'Network',
    lines: [
      '$ curl -I https://example.com',
      'HTTP/2 200',
      '$ wget -P ./dl https://example.com/file.zip',
      'saved ./dl/file.zip',
    ],
  },
  {
    cat: 'Archive',
    lines: [
      '$ tar -czf backup.tar.gz src/',
      '$ tar -tzf backup.tar.gz | head -n 3',
      'src/',
      'src/commands/',
      'src/commands/ls.ps1',
    ],
  },
]

const PLAYGROUND: { name: string; example: string; out: string[] }[] = [
  { name: 'ls', example: 'ls -la', out: ['drwxr-xr-x  4 root root 4096 Dec 06 22:47 .', '-rw-r--r--  1 root root  489 Dec 05 23:01 profile.ps1'] },
  { name: 'grep', example: 'grep -rn "TODO" ./src', out: ['./src/commands/sed.ps1:41:  # TODO: in-place editing', './src/helpers/flags.ps1:12:  # TODO: cache flag map'] },
  { name: 'tail -f', example: 'tail -f app.log', out: ['[12:01:33] request GET /health 200 3ms', '[12:01:34] request GET /health 200 2ms'] },
  { name: 'sort', example: 'sort -rn -k2 scores.txt', out: ['91 ana', '87 bruno', '72 carla'] },
  { name: 'cut', example: "cut -d ',' -f 1,3 data.csv", out: ['name,role', 'ana,dev', 'bruno,ops'] },
  { name: 'sed', example: 'sed s/foo/bar/g file.txt', out: ['bar initialized', 'bar complete'] },
  { name: 'find', example: 'find . -name "*.log" -maxdepth 2', out: ['./logs/app.log', './logs/error.log'] },
  { name: 'wc', example: 'wc -l *.ps1', out: [' 41 deploy.ps1', ' 87 test.ps1', '128 total'] },
  { name: 'which', example: 'which pwsh', out: ['/usr/local/bin/pwsh'] },
  { name: 'du', example: 'du -sh .', out: ['1.4G	.'] },
]

function Terminal({ lines }: { lines: string[] }) {
  return (
    <div className="terminal" aria-label="terminal example">
      <div className="terminal-dots">
        <span /><span /><span />
      </div>
      <pre>
        {lines.map((l, i) => (
          <div key={i} className={l.startsWith('$') ? 'prompt' : 'out'}>{l}</div>
        ))}
      </pre>
    </div>
  )
}

function DemoTerminal() {
  const ref = useRef<HTMLDivElement>(null)
  const [inView, setInView] = useState(false)
  const [display, setDisplay] = useState<Line[]>([])
  const [typing, setTyping] = useState(true)
  const [paused, setPaused] = useState(false)
  const pausedRef = useRef(false)
  const reduced = typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches

  useEffect(() => {
    if (reduced) return
    const el = ref.current
    if (!el) return
    const obs = new IntersectionObserver(
      ([e]) => { if (e.isIntersecting) setInView(true) },
      { threshold: 0.3 },
    )
    obs.observe(el)
    return () => obs.disconnect()
  }, [reduced])

  useEffect(() => {
    if (reduced || !inView) return
    let si = 0, li = 0, ch = 0
    let cancelled = false
    let timer = 0
    const tick = () => {
      if (cancelled) return
      if (pausedRef.current) {
        timer = window.setTimeout(tick, 400)
        return
      }
      const scenario = DEMO[si % DEMO.length]
      if (li >= scenario.length) {
        setTyping(false)
        timer = window.setTimeout(() => {
          si = (si + 1) % DEMO.length
          li = 0
          ch = 0
          setDisplay([])
          setTyping(true)
          timer = window.setTimeout(tick, 400)
        }, 3600)
        return
      }
      const line = scenario[li]
      if (line.kind === 'cmd') {
        ch++
        setDisplay(prev => {
          const next = prev.slice(0, li)
          next[li] = { kind: 'cmd', text: '$ ' + line.text.slice(0, ch) }
          return next
        })
        if (ch >= line.text.length) {
          li++
          ch = 0
          timer = window.setTimeout(tick, 350)
        } else {
          timer = window.setTimeout(tick, 28 + Math.random() * 55)
        }
      } else {
        setDisplay(prev => {
          const next = prev.slice(0, li)
          next[li] = line
          return next
        })
        li++
        timer = window.setTimeout(tick, 130)
      }
    }
    timer = window.setTimeout(tick, 400)
    return () => { cancelled = true; window.clearTimeout(timer) }
  }, [inView, reduced])

  const togglePause = () => {
    pausedRef.current = !pausedRef.current
    setPaused(pausedRef.current)
  }

  const staticScenario = DEMO[0]
  return (
    <div className="terminal demo-terminal" ref={ref} aria-label="looping terminal demo">
      <div className="terminal-dots">
        <span /><span /><span />
        {!reduced && (
          <button type="button" className="demo-toggle" aria-pressed={paused} onClick={togglePause}>
            {paused ? 'resume' : 'pause'}
          </button>
        )}
      </div>
      <pre>
        {reduced
          ? staticScenario.map((l, i) => (
              <div key={i} className={l.kind === 'cmd' ? 'prompt' : 'out'}>
                {l.kind === 'cmd' ? '$ ' + l.text : l.text}
              </div>
            ))
          : display.map((l, i) => (
              <div key={i} className={l.kind === 'cmd' ? 'prompt' : 'out'}>
                {l.text}
                {i === display.length - 1 && typing && <span className="cursor" />}
              </div>
            ))}
        {!reduced && display.length === 0 && <span className="cursor" />}
      </pre>
    </div>
  )
}

function CommandCard({ name, wraps, flags, example }: (typeof COMMANDS)[number]) {
  return (
    <article className="cmd-card">
      <h3>{name}</h3>
      <p className="cmd-wraps">wraps {wraps}</p>
      <code className="cmd-flags">{flags}</code>
      <code className="cmd-example">{example}</code>
    </article>
  )
}

export default function App() {
  const [sel, setSel] = useState(0)
  const picked = PLAYGROUND[sel]
  const [search, setSearch] = useState('')
  const q = search.trim().toLowerCase()
  const filtered = q
    ? COMMANDS.filter((c) =>
        c.name.toLowerCase().includes(q) ||
        c.wraps.toLowerCase().includes(q) ||
        c.flags.toLowerCase().includes(q) ||
        c.category.toLowerCase().includes(q),
      )
    : null

  return (
    <div className="site">
      <header className="nav">
        <span className="nav-brand"><img src="favicon.svg" alt="" className="nav-icon" />powershell-<em>linux-style</em></span>
        <input
          type="search"
          className="nav-search"
          placeholder="Search commands…"
          value={search}
          onChange={(e) => {
            setSearch(e.target.value)
            if (e.target.value.trim()) {
              document.getElementById('commands')?.scrollIntoView({ behavior: 'smooth' })
            }
          }}
          aria-label="search commands"
        />
        <nav>
          <a href="#install">install</a>
          <a href="#demo">demo</a>
          <a href="#commands">commands</a>
          <a href="https://github.com/dev-vinicius-andrade/powershell-linux-style">github</a>
        </nav>
      </header>

      <main>
        <section className="hero">
          <h1>Your Linux fingers,<br />PowerShell's brain.</h1>
          <p className="hero-sub">
            GNU-style commands for PowerShell: <code>ls -la</code>, <code>grep -rn</code>,{' '}
            <code>tail -f</code>, <code>sed</code>, <code>awk</code> — pipeline-native and tested.
          </p>
          <div className="hero-ctas">
            <a className="btn-primary" href="#install">Get started</a>
            <a className="btn-secondary" href="#demo">Watch it run</a>
          </div>
        </section>

        <section id="install" className="section">
          <h2>Install</h2>
          <p>One line on any OS with pwsh 7+ — no build step, auto-loads in new sessions.</p>
          <Terminal
            lines={[
              '$ irm https://raw.githubusercontent.com/dev-vinicius-andrade/powershell-linux-style/main/install.ps1 | iex',
              'Installed powershell-linux-style 0.1.0',
              '$ ls -la   # auto-loaded, just works',
            ]}
          />
        </section>

        <section id="demo" className="section">
          <h2>See it run</h2>
          <p>Real commands from the module, typed live on a loop — pause it whenever you want to read.</p>
          <DemoTerminal />
        </section>

        <section id="usage" className="section">
          <h2>Pipeline-native</h2>
          <p>
            Every command works in <code>|</code> chains exactly like bash. Text commands emit
            plain strings by default; object commands emit rich objects — the pipe never breaks.
          </p>
          <Terminal
            lines={[
              '$ cat *.log | grep -i error | sort -u | head -n 20',
              '$ find . -name "*.ps1" | wc -l',
              '42',
              '$ du -sh . && tar -czf backup.tar.gz src/',
            ]}
          />
        </section>

        <section id="playground" className="section">
          <h2>Try a command</h2>
          <p>Pick one and see its output.</p>
          <div className="chips" aria-label="pick a command">
            {PLAYGROUND.map((p, i) => (
              <button
                key={p.name}
                type="button"
                aria-pressed={i === sel}
                className={i === sel ? 'chip active' : 'chip'}
                onClick={() => setSel(i)}
              >
                {p.name}
              </button>
            ))}
          </div>
          <Terminal lines={['$ ' + picked.example, ...picked.out]} />
          <p className="deviations">
            Honest parity: where PowerShell semantics differ — grep emits match objects, aliases are
            case-insensitive (tar spells <code>-C</code> as <code>-ChangeDir</code>) — each command's help documents it.
          </p>
        </section>

        <section id="gallery" className="section">
          <h2>Everyday pipelines</h2>
          <p>What a week with the module looks like, one terminal per job.</p>
          <div className="gallery-grid">
            {GALLERY.map((g) => (
              <div key={g.cat} className="gallery-item">
                <h3 className="cmd-cat">{g.cat}</h3>
                <Terminal lines={g.lines} />
              </div>
            ))}
          </div>
        </section>

        <section id="commands" className="section">
          <h2>The commands</h2>
                    {filtered !== null ? (
            filtered.length === 0 ? (
              <p className="cmd-empty">No commands match "{search}".</p>
            ) : (
              <div className="cmd-grid">
                {filtered.map((c) => (
                  <CommandCard key={c.name} {...c} />
                ))}
              </div>
            )
          ) : (
            CATEGORIES.map((cat) => (
              <div key={cat} className="cmd-group">
                <h3 className="cmd-cat">{cat}</h3>
                <div className="cmd-grid">
                  {COMMANDS.filter((c) => c.category === cat).map((c) => (
                    <CommandCard key={c.name} {...c} />
                  ))}
                </div>
              </div>
            ))
          )}
        </section>
      </main>

      <footer className="footer">
        <span>MIT · pwsh 7+ · 26 commands · 286 tests</span>
        <a href="https://github.com/dev-vinicius-andrade/powershell-linux-style">dev-vinicius-andrade/powershell-linux-style</a>
      </footer>
    </div>
  )
}
