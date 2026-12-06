function Format-LinuxOutput {
    <#
    .SYNOPSIS
        Shared formatting helper for Linux-style command output.
    .DESCRIPTION
        Converts PowerShell objects to Linux-like text representation when needed.
        Used by commands that must print text rather than pass objects downstream.
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        [object]$InputObject,

        [ValidateSet('ls-long', 'ls-short', 'grep')]
        [string]$Format = 'ls-short'
    )

    process {
        switch ($Format) {
            'ls-long' {
                # Mimic `ls -l` output: permissions links owner group size date name
                $item = $InputObject
                $mode = if ($item.PSIsContainer) { 'd' } else { '-' }
                $mode += 'rwxr-xr-x'  # Simplified; real perms need platform-specific logic
                $size = if ($item.PSIsContainer) { 4096 } else { $item.Length }
                $date = $item.LastWriteTime.ToString('MMM dd HH:mm')
                '{0} {1,3} {2,-8} {3,-8} {4,8} {5} {6}' -f $mode, 1, $env:USERNAME, $env:USERNAME, $size, $date, $item.Name
            }
            'ls-short' {
                $InputObject.Name
            }
            'grep' {
                # filename:linenumber:line format
                '{0}:{1}:{2}' -f $InputObject.Filename, $InputObject.LineNumber, $InputObject.Line
            }
        }
    }
}