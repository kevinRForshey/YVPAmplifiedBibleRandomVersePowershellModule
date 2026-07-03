#Requires -Version 7.0
<#
    RandomAmplifiedVerse.psm1

    Public surface: Get-RandomAmplifiedVerse
    Everything else stays private to this module — the profile that imports
    it should only ever need to know one command name.
#>

Set-StrictMode -Version Latest

$script:ApiBase = 'https://api.youversion.com/v1'

function Get-YvpAppKey {
    [CmdletBinding()]
    param()

    $key = $env:YVP_APP_KEY
    if ([string]::IsNullOrWhiteSpace($key)) {
        throw "YVP_APP_KEY environment variable is not set."
    }
    return $key
}

function Invoke-YvpApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Uri,
        [Parameter(Mandatory)][string]$AppKey
    )

    $headers = @{ 'X-YVP-App-Key' = $AppKey }
    # TimeoutSec matters here specifically because this runs on shell startup —
    # a hung API call shouldn't mean a hung terminal.
    return Invoke-RestMethod -Uri $Uri -Headers $headers -Method Get -TimeoutSec 5
}

function Get-AmplifiedBibleId {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$AppKey
    )

    $uri = "$script:ApiBase/bibles?language_ranges%5B%5D=en&fields%5B%5D=id&fields%5B%5D=abbreviation&page_size=*"
    $response = Invoke-YvpApi -Uri $uri -AppKey $AppKey

    $amp = $response.data | Where-Object { $_.abbreviation -eq 'AMP' } | Select-Object -First 1
    if (-not $amp) {
        throw "AMP not found in the Bible collection available to this app key."
    }

    return $amp.id
}

function Get-BibleIndex {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][int]$BibleId,
        [Parameter(Mandatory)][string]$AppKey
    )

    $uri = "$script:ApiBase/bibles/$BibleId/index"
    return Invoke-YvpApi -Uri $uri -AppKey $AppKey
}

function Get-RandomPassageId {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$BibleIndex
    )

    $book = Get-Random -InputObject $BibleIndex.books
    $chapter = Get-Random -InputObject $book.chapters
    $verse = Get-Random -InputObject $chapter.verses

    return $verse.passage_id
}

function Get-BiblePassage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][int]$BibleId,
        [Parameter(Mandatory)][string]$PassageId,
        [Parameter(Mandatory)][string]$AppKey
    )

    $uri = "$script:ApiBase/bibles/$BibleId/passages/$PassageId"
    return Invoke-YvpApi -Uri $uri -AppKey $AppKey
}

function Get-RandomAmplifiedVerse {
    <#
    .SYNOPSIS
        Returns a random verse from the Amplified Bible (AMP) as a string.
    .DESCRIPTION
        The only public function in this module. It has one job: fetch a
        verse and return it as text. It does NOT decide how that text gets
        displayed (Write-Host, cowsay, a toast notification, whatever) —
        that's the caller's concern, not this module's.

        On failure this throws, same as any normal PowerShell command. Use
        -Quiet if you want a caught failure to return $null instead of
        propagating — useful for callers that don't already have their own
        try/catch.
    .OUTPUTS
        System.String
    #>
    [CmdletBinding()]
    param(
        [switch]$Quiet
    )

    try {
        $appKey = Get-YvpAppKey
        $bibleId = Get-AmplifiedBibleId -AppKey $appKey
        $index = Get-BibleIndex -BibleId $bibleId -AppKey $appKey
        $passageId = Get-RandomPassageId -BibleIndex $index
        $passage = Get-BiblePassage -BibleId $bibleId -PassageId $passageId -AppKey $appKey

        return "$($passage.reference) (AMP) -- $($passage.content)"
    }
    catch {
        if ($Quiet) {
            return $null
        }
        throw
    }
}

Export-ModuleMember -Function Get-RandomAmplifiedVerse