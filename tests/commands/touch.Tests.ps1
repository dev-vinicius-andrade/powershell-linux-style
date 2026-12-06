BeforeAll {
    . "$PSScriptRoot/../../src/commands/touch.ps1"
}

Describe 'touch' {
    BeforeEach {
        $script:testDir = Join-Path ([System.IO.Path]::GetTempPath()) "touch-tests-$(Get-Random)"
        New-Item -Path $script:testDir -ItemType Directory -Force | Out-Null
    }

    AfterEach {
        if (Test-Path $script:testDir) {
            Remove-Item -Path $script:testDir -Recurse -Force
        }
    }

    It 'Creates new empty file' {
        $file = Join-Path $script:testDir 'newfile.txt'
        touch $file
        Test-Path $file | Should -BeTrue
    }

    It 'Updates existing file LastWriteTime' {
        $file = Join-Path $script:testDir 'existing.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        $oldTime = (Get-Item $file).LastWriteTime
        Start-Sleep -Milliseconds 50
        touch $file
        $newTime = (Get-Item $file).LastWriteTime
        $newTime | Should -BeGreaterThan $oldTime
    }

    It 'Handles multiple files at once' {
        $f1 = Join-Path $script:testDir 'multi1.txt'
        $f2 = Join-Path $script:testDir 'multi2.txt'
        $f3 = Join-Path $script:testDir 'multi3.txt'
        touch $f1, $f2, $f3
        Test-Path $f1 | Should -BeTrue
        Test-Path $f2 | Should -BeTrue
        Test-Path $f3 | Should -BeTrue
    }

    It '-c does not create nonexistent file' {
        $file = Join-Path $script:testDir 'nocreate.txt'
        touch -c $file
        Test-Path $file | Should -BeFalse
    }

    It '-d sets specific date' {
        $file = Join-Path $script:testDir 'dated.txt'
        touch -d "2024-06-15 14:30:00" $file
        $item = Get-Item $file
        $item.LastWriteTime.Year | Should -Be 2024
        $item.LastWriteTime.Month | Should -Be 6
        $item.LastWriteTime.Day | Should -Be 15
    }

    It '-r copies reference file timestamp' {
        $refFile = Join-Path $script:testDir 'reference.txt'
        $targetFile = Join-Path $script:testDir 'target.txt'
        New-Item -Path $refFile -ItemType File -Force | Out-Null
        $refTime = [datetime]::new(2023, 3, 20, 9, 0, 0)
        (Get-Item $refFile).LastWriteTime = $refTime
        touch -r $refFile $targetFile
        $target = Get-Item $targetFile
        $target.LastWriteTime.Year | Should -Be 2023
        $target.LastWriteTime.Month | Should -Be 3
        $target.LastWriteTime.Day | Should -Be 20
    }

    It 'Nonexistent reference file produces error' {
        $file = Join-Path $script:testDir 'frommissing.txt'
        $missingRef = Join-Path $script:testDir 'doesnotexist.txt'
        { touch -r $missingRef $file } | Should -Throw
    }

    It 'Created file is empty (0 bytes)' {
        $file = Join-Path $script:testDir 'empty.txt'
        touch $file
        (Get-Item $file).Length | Should -Be 0
    }

    It 'Parent directory must exist (no auto-create)' {
        $file = Join-Path $script:testDir 'nonexistent-dir/file.txt'
        { touch $file } | Should -Throw
    }

    It 'Returns silently (no stdout output)' {
        $file = Join-Path $script:testDir 'silent.txt'
        $output = touch $file 2>$null
        $output | Should -BeNullOrEmpty
    }

    It '-a updates access time or falls back to write time' {
        $file = Join-Path $script:testDir 'accesstime.txt'
        touch $file
        $oldTime = (Get-Item $file).LastWriteTime
        Start-Sleep -Milliseconds 50
        touch -a $file
        $item = Get-Item $file
        # On Linux, LastAccessTime may update; on some platforms it falls back to LastWriteTime
        ($item.LastAccessTime -gt $oldTime) -or ($item.LastWriteTime -gt $oldTime) | Should -BeTrue
    }

    It '-m explicitly updates modification time only' {
        $file = Join-Path $script:testDir 'modtime.txt'
        New-Item -Path $file -ItemType File -Force | Out-Null
        $oldAccess = (Get-Item $file).LastAccessTime
        Start-Sleep -Milliseconds 50
        touch -m $file
        $item = Get-Item $file
        $item.LastWriteTime | Should -BeGreaterThan $oldAccess
    }
}