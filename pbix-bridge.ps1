# Local read-only bridge between DAX Studio (in the browser) and any Power BI Desktop
# files you currently have open. It does NOT read .pbix files from disk — it connects to
# the local Analysis Services (Tabular) engine that Power BI Desktop spins up per open file,
# the same way DAX Studio/Tabular Editor do, using the ADOMD.NET client library that ships
# inside your Power BI Desktop install (no separate download/install required).
#
# Binds to localhost only. Read-only: exposes table/column/measure names, types, measure
# DAX text, and query results from EVALUATE statements you send it (DAX's EVALUATE/DEFINE
# MEASURE are query-only — they can preview an unsaved measure but can't write anything
# back to the model or the .pbix file).
#
# Usage: powershell -File pbix-bridge.ps1   (leave the window open while using DAX Studio)

$Port = 51120
$AdomdDllCandidates = @(
    "C:\Program Files\Microsoft Power BI Desktop\bin\Microsoft.PowerBI.AdomdClient.dll",
    "${env:LOCALAPPDATA}\Microsoft\WindowsApps\Microsoft Power BI Desktop_8wekyb3d8bbwe\Microsoft.PowerBI.AdomdClient.dll"
)
$AdomdDll = $AdomdDllCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $AdomdDll) {
    Write-Host "Could not find Microsoft.PowerBI.AdomdClient.dll under a known Power BI Desktop install path." -ForegroundColor Red
    Write-Host "Edit `$AdomdDllCandidates at the top of this script to point at your install's bin folder." -ForegroundColor Red
    exit 1
}
[void][System.Reflection.Assembly]::LoadFrom($AdomdDll)
Add-Type -AssemblyName System.Web

$DataTypeMap = @{ 2 = "string"; 6 = "number"; 8 = "number"; 10 = "number"; 9 = "date"; 11 = "boolean" }

function Get-OpenReports {
    # Each open .pbix runs its own msmdsrv.exe (Tabular engine) as a child process of the
    # PBIDesktop.exe window that opened it. We match parent->child to pair a window title
    # with the right engine port, and skip any orphaned engine with no live parent window.
    $desktops = @{}
    Get-Process -Name PBIDesktop -ErrorAction SilentlyContinue | ForEach-Object {
        $desktops[$_.Id] = $_.MainWindowTitle -replace '\s*-\s*Power BI Desktop\s*$', ''
    }
    $engines = Get-CimInstance Win32_Process -Filter "Name='msmdsrv.exe'" -ErrorAction SilentlyContinue
    $reports = @()
    foreach ($e in $engines) {
        if (-not $desktops.ContainsKey([int]$e.ParentProcessId)) { continue }
        if ($e.CommandLine -notmatch '-s\s+"([^"]+)"') { continue }
        $dataDir = $Matches[1]
        $portFile = Join-Path $dataDir "msmdsrv.port.txt"
        if (-not (Test-Path $portFile)) { continue }
        $enginePort = (Get-Content $portFile -Raw -Encoding Unicode) -replace '\D', ''
        if (-not $enginePort) { continue }
        $reports += [pscustomobject]@{
            id    = [int]$e.ParentProcessId
            title = $desktops[[int]$e.ParentProcessId]
            port  = [int]$enginePort
        }
    }
    return $reports
}

function Invoke-Dmv($conn, $sql) {
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = $sql
    $reader = $cmd.ExecuteReader()
    $rows = @()
    while ($reader.Read()) {
        $row = @{}
        for ($i = 0; $i -lt $reader.FieldCount; $i++) { $row[$reader.GetName($i)] = $reader.GetValue($i) }
        $rows += ,$row
    }
    $reader.Close()
    return $rows
}

function Get-Schema([int]$enginePort) {
    $conn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$enginePort")
    $conn.Open()
    try {
        $catalog = (Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.DBSCHEMA_CATALOGS' | Select-Object -First 1).CATALOG_NAME
        $conn.Close()
        $conn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$enginePort;Catalog=$catalog")
        $conn.Open()

        $allTableRows = Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.TMSCHEMA_TABLES'
        $tableRows = $allTableRows | Where-Object { -not $_.IsHidden }
        $colRows = Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.TMSCHEMA_COLUMNS' | Where-Object { -not $_.IsHidden -and $_.Type -eq 1 }
        $measRows = Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.TMSCHEMA_MEASURES' | Where-Object { -not $_.IsHidden }
        $relRows = Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.TMSCHEMA_RELATIONSHIPS'

        $tableNameById = @{}
        $allTableRows | ForEach-Object { $tableNameById[[string]$_.ID] = $_.Name }

        $tables = @()
        foreach ($t in $tableRows) {
            $cols = $colRows | Where-Object { $_.TableID -eq $t.ID } | ForEach-Object {
                $name = if ($_.ExplicitName) { $_.ExplicitName } else { $_.InferredName }
                $dt = if ($_.ExplicitDataType -and $_.ExplicitDataType -ne 19) { $_.ExplicitDataType } else { $_.InferredDataType }
                [pscustomobject]@{ name = $name; type = $(if ($DataTypeMap.ContainsKey([int]$dt)) { $DataTypeMap[[int]$dt] } else { "string" }) }
            }
            if ($cols.Count -gt 0) {
                $tables += [pscustomobject]@{ name = $t.Name; columns = @($cols) }
            }
        }

        $measures = $measRows | ForEach-Object {
            [pscustomobject]@{ name = $_.Name; dax = ($_.Expression -replace '^\s+|\s+$', '') }
        }

        # Kept as table-name pairs (not IDs) so the client can reason about the relationship
        # graph without a second lookup; hidden tables (e.g. auto date tables) are included
        # here even though they're excluded from "tables" above, since a relationship path
        # can legitimately run through one.
        $relationships = $relRows | ForEach-Object {
            [pscustomobject]@{
                fromTable = $tableNameById[[string]$_.FromTableID]
                toTable   = $tableNameById[[string]$_.ToTableID]
                isActive  = [bool]$_.IsActive
            }
        } | Where-Object { $_.fromTable -and $_.toTable }

        return [pscustomobject]@{ tables = @($tables); measures = @($measures); relationships = @($relationships) }
    } finally {
        if ($conn.State -eq 'Open') { $conn.Close() }
    }
}

function Invoke-DaxQuery([int]$enginePort, [string]$daxText, [int]$MaxRows = 500) {
    $conn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$enginePort")
    $conn.Open()
    try {
        $catalog = (Invoke-Dmv $conn 'SELECT * FROM $SYSTEM.DBSCHEMA_CATALOGS' | Select-Object -First 1).CATALOG_NAME
        $conn.Close()
        $conn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection("Data Source=localhost:$enginePort;Catalog=$catalog")
        $conn.Open()

        $cmd = $conn.CreateCommand()
        $cmd.CommandText = $daxText
        $cmd.CommandTimeout = 30
        $reader = $cmd.ExecuteReader()
        $colNames = @()
        for ($i = 0; $i -lt $reader.FieldCount; $i++) {
            # DAX returns columns like "Financial_Time[Year]" or "[MeasureName]" — strip to a bare display name.
            $raw = $reader.GetName($i)
            $clean = $raw -replace "^.*\[([^\]]+)\]$", '$1'
            $colNames += $clean
        }
        $rows = @()
        $truncated = $false
        while ($reader.Read()) {
            if ($rows.Count -ge $MaxRows) { $truncated = $true; break }
            $row = [ordered]@{}
            for ($i = 0; $i -lt $reader.FieldCount; $i++) {
                $val = $reader.GetValue($i)
                if ($val -is [DBNull]) { $row[$colNames[$i]] = $null }
                elseif ($val -is [DateTime]) { $row[$colNames[$i]] = $val.ToString("yyyy-MM-ddTHH:mm:ss") }
                else { $row[$colNames[$i]] = $val }
            }
            $rows += ,$row
        }
        $reader.Close()
        return [pscustomobject]@{ columns = $colNames; rows = @($rows); truncated = $truncated }
    } finally {
        if ($conn.State -eq 'Open') { $conn.Close() }
    }
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "PBIX bridge listening on http://localhost:$Port/  (Ctrl+C to stop)" -ForegroundColor Green

while ($listener.IsListening) {
    $context = $listener.GetContext()
    $req = $context.Request
    $res = $context.Response
    $res.Headers.Add("Access-Control-Allow-Origin", "*")
    $res.Headers.Add("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
    $res.Headers.Add("Access-Control-Allow-Headers", "content-type")
    $res.ContentType = "application/json; charset=utf-8"
    try {
        $path = $req.Url.AbsolutePath
        if ($req.HttpMethod -eq "OPTIONS") {
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('{}')
        } elseif ($path -eq "/reports") {
            $reports = @(Get-OpenReports)
            $body = ConvertTo-Json -InputObject $reports -Depth 5
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
        } elseif ($path -eq "/schema") {
            $qs = [System.Web.HttpUtility]::ParseQueryString($req.Url.Query)
            $id = [int]$qs["id"]
            $report = Get-OpenReports | Where-Object { $_.id -eq $id } | Select-Object -First 1
            if (-not $report) { throw "That Power BI Desktop window isn't open anymore." }
            $schema = Get-Schema -enginePort $report.port
            $bytes = [System.Text.Encoding]::UTF8.GetBytes(($schema | ConvertTo-Json -Depth 8))
        } elseif ($path -eq "/evaluate" -and $req.HttpMethod -eq "POST") {
            $bodyReader = New-Object System.IO.StreamReader($req.InputStream, $req.ContentEncoding)
            $bodyText = $bodyReader.ReadToEnd()
            $bodyReader.Close()
            $reqBody = $bodyText | ConvertFrom-Json
            $id = [int]$reqBody.id
            $daxText = [string]$reqBody.dax
            $report = Get-OpenReports | Where-Object { $_.id -eq $id } | Select-Object -First 1
            if (-not $report) { throw "That Power BI Desktop window isn't open anymore." }
            $maxRows = if ($reqBody.maxRows) { [int]$reqBody.maxRows } else { 500 }
            $result = Invoke-DaxQuery -enginePort $report.port -daxText $daxText -MaxRows $maxRows
            $bytes = [System.Text.Encoding]::UTF8.GetBytes(($result | ConvertTo-Json -Depth 8))
        } else {
            $res.StatusCode = 404
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('{"error":"not found"}')
        }
        $res.ContentLength64 = $bytes.Length
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
    } catch {
        $res.StatusCode = 500
        $errBytes = [System.Text.Encoding]::UTF8.GetBytes((@{ error = $_.Exception.Message } | ConvertTo-Json))
        $res.ContentLength64 = $errBytes.Length
        $res.OutputStream.Write($errBytes, 0, $errBytes.Length)
    } finally {
        $res.Close()
    }
}
