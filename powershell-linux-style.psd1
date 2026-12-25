@{
    RootModule        = 'powershell-linux-style.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890'
    Author            = 'Vinicius Andrade'
    Description       = 'Linux/Bash-style commands for PowerShell — experience parity, not reimplementations.'
    PowerShellVersion = '7.0'
    FunctionsToExport = @(
        'ls',
        'grep',
        'cat',
        'head',
        'tail',
        'uniq',
        'sort',
        'touch',
        'wc',
        'find',
        'rm',
        'cp',
        'mv',
        'mkdir',
        'which',
        'env',
        'cut',
        'sed',
        'awk',
        'du',
        'chmod',
        'tar',
        'curl',
        'wget',
        'less',
        'more',
        'mlc',
        'ps',
        'kill',
        'ping',
        'df',
        'ip',
        'ifconfig',
        'echo',
        'pwd',
        'date',
        'hostname',
        'whoami',
        'clear',
        'tree',
        'nproc',
        'basename',
        'dirname',
        'uptime',
        'stat',
        'seq',
        'xargs',
        'free',
        'alias',
        'unalias',
        'history',
        'input'
    )
    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @('linux', 'bash', 'gnu', 'shell', 'cross-platform', 'cli', 'terminal')
            LicenseUri   = 'https://github.com/dev-vinicius-andrade/powershell-linux-style/blob/main/LICENSE'
            ProjectUri   = 'https://github.com/dev-vinicius-andrade/powershell-linux-style'
            ReleaseNotes = '39 commands: ls, grep, cat, head, tail (-f), less, more, wc, sort, uniq, find, cut, sed, awk, touch, mkdir, rm, cp, mv, chmod, du, which, env, curl, wget, tar, mlc, ps, kill, ping, df, ip, ifconfig, echo, pwd, date, hostname, whoami, clear.'
        }
    }
}