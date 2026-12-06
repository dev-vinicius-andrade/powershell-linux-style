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
        'wget'
    )
    CmdletsToExport   = @()
    VariablesToExport  = @()
    AliasesToExport    = @()
}