function nproc {
    <#
    .SYNOPSIS
        Linux-style nproc for PowerShell.
    .DESCRIPTION
        Prints the number of processing units available to the current
        process as an integer string. The value comes from
        [System.Environment]::ProcessorCount.

        --all prints the number of CPUs in the system, ignoring any
        affinity mask. On this implementation --all returns the same
        value as the default, since ProcessorCount already reports the
        available processing units.

        --ignore takes a comma-separated list of CPU numbers to exclude.
        It is not supported on Windows (there is no per-CPU affinity
        mask to subtract from), so a warning is emitted and the list
        is ignored.

        Takes no positional arguments. Pipeline input is accepted and
        ignored; the count is printed once.
    .PARAMETER All
        Print the number of CPUs in the system, ignoring affinity.
        Alias: --all
    .PARAMETER Ignore
        Comma-separated list of CPU numbers to ignore. Unsupported on
        Windows; a warning is emitted and the list is ignored.
        Alias: --ignore
    .EXAMPLE
        nproc
    .EXAMPLE
        nproc --all
    .EXAMPLE
        nproc --ignore 0,1
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline)]
        $InputObject,

        [switch]$All,

        [string[]]$Ignore
    )

    process {
        # Input is intentionally ignored (nproc takes no arguments).
    }

    end {
        if ($PSBoundParameters.ContainsKey('Ignore')) {
            Write-Warning "nproc: --ignore is not supported on Windows; ignoring '$($Ignore -join ',')"
        }
        Write-Output ([string][System.Environment]::ProcessorCount)
    }
}
