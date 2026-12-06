BeforeAll {
    . $PSScriptRoot/../../src/commands/tar.ps1
}

Describe 'tar' {
    BeforeEach {
        $testDir = Join-Path ([System.IO.Path]::GetTempPath()) ("tar-test-" + [guid]::NewGuid().ToString('N'))
        New-Item -Path $testDir -ItemType Directory -Force | Out-Null
        Push-Location $testDir
        New-Item -Path src -ItemType Directory | Out-Null
        'hello world' | Set-Content src/a.txt
        'second file' | Set-Content src/b.txt
    }
    AfterEach {
        Pop-Location
        Remove-Item $testDir -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'creates an archive from a directory with -c -f' {
        tar -c -f archive.tar ./src
        $LASTEXITCODE | Should -Be 0
        Test-Path ./archive.tar | Should -BeTrue
    }

    It '-z produces a gzip archive (magic bytes 1f 8b)' {
        tar -c -z -f archive.tar.gz ./src
        $bytes = [System.IO.File]::ReadAllBytes((Join-Path $testDir 'archive.tar.gz'))[0..1]
        $bytes[0] | Should -Be 0x1f
        $bytes[1] | Should -Be 0x8b
    }

    It '-t lists archive contents' {
        tar -c -f archive.tar ./src
        $listing = tar -t -f archive.tar
        ($listing -join "`n") | Should -Match 'a\.txt'
        ($listing -join "`n") | Should -Match 'b\.txt'
    }

    It '-x with -C extracts into the target directory with matching contents' {
        tar -c -f archive.tar ./src
        tar -x -f archive.tar -ChangeDir ./out
        Test-Path ./out/src/a.txt | Should -BeTrue
        Get-Content ./out/src/a.txt -Raw | Should -Match 'hello world'
    }

    It '-v lists files during create' {
        $output = tar -c -v -f archive.tar ./src 2>$null
        ($output -join "`n") | Should -Match 'a\.txt'
    }

    It 'accepts multiple source paths in one archive' {
        'top level' | Set-Content top.txt
        tar -c -f archive.tar ./src ./top.txt
        $listing = tar -t -f archive.tar
        ($listing -join "`n") | Should -Match 'a\.txt'
        ($listing -join "`n") | Should -Match 'top\.txt'
    }

    It 'round-trips: create then extract reproduces contents exactly' {
        tar -c -z -f archive.tar.gz ./src
        tar -x -z -f archive.tar.gz -ChangeDir ./out
        (Get-FileHash ./src/a.txt).Hash | Should -Be (Get-FileHash ./out/src/a.txt).Hash
        (Get-FileHash ./src/b.txt).Hash | Should -Be (Get-FileHash ./out/src/b.txt).Hash
    }

    It 'errors clearly on nonexistent source path' {
        { tar -c -f archive.tar ./does-not-exist } | Should -Throw '*No such file or directory*'
    }

    It 'errors when both create and extract are given' {
        { tar -c -x -f archive.tar } | Should -Throw '*only one*'
    }

    It 'errors when tar binary is missing' {
        Mock Get-Command { $null } -ParameterFilter { $Name -eq 'tar' }
        { tar -c -f archive.tar ./src } | Should -Throw '*command not found*'
    }
}
