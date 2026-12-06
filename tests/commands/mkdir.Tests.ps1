BeforeAll {
    . "$PSScriptRoot/../../src/commands/mkdir.ps1"
}

Describe 'mkdir' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "mkdir-tests-$(Get-Random)"
        New-Item -Path $script:testDir -ItemType Directory -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force
        }
    }

    It 'Creates a single directory' {
        $dir = Join-Path $script:testDir 'singledir'
        mkdir $dir
        Test-Path $dir | Should -BeTrue
        (Get-Item $dir).PSIsContainer | Should -BeTrue
    }

    It 'Creates multiple directories' {
        $d1 = Join-Path $script:testDir 'multi1'
        $d2 = Join-Path $script:testDir 'multi2'
        $d3 = Join-Path $script:testDir 'multi3'
        mkdir $d1 $d2 $d3
        Test-Path $d1 | Should -BeTrue
        Test-Path $d2 | Should -BeTrue
        Test-Path $d3 | Should -BeTrue
    }

    It '-p creates nested parent directories' {
        $nested = Join-Path $script:testDir 'a/b/c'
        mkdir -p $nested
        Test-Path $nested | Should -BeTrue
        (Get-Item $nested).PSIsContainer | Should -BeTrue
    }

    It '-p does not error if directory exists' {
        $dir = Join-Path $script:testDir 'existingdir'
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
        { mkdir -p $dir } | Should -Not -Throw
    }

    It 'Without -p, errors on missing parent' {
        $dir = Join-Path $script:testDir 'nonexistent/child'
        { mkdir $dir } | Should -Throw
    }

    It 'Without -p, errors if directory exists' {
        $dir = Join-Path $script:testDir 'alreadyexists'
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
        { mkdir $dir } | Should -Throw
    }

    It '-v outputs created directory names' {
        $dir = Join-Path $script:testDir 'verbosedir'
        $output = mkdir -v $dir
        $output | Should -Match 'verbosedir'
    }

    It 'Created directory is empty' {
        $dir = Join-Path $script:testDir 'emptydir'
        mkdir $dir
        $contents = Get-ChildItem -Path $dir -Force
        $contents.Count | Should -Be 0
    }

    It 'Nested -p creates full path' {
        $deep = Join-Path $script:testDir 'x/y/z/w'
        mkdir -p $deep
        Test-Path $deep | Should -BeTrue
        Test-Path (Join-Path $script:testDir 'x') | Should -BeTrue
        Test-Path (Join-Path $script:testDir 'x/y') | Should -BeTrue
        Test-Path (Join-Path $script:testDir 'x/y/z') | Should -BeTrue
    }

    It 'Returns silently by default' {
        $dir = Join-Path $script:testDir 'silentdir'
        $output = mkdir $dir 2>$null
        $output | Should -BeNullOrEmpty
    }
}