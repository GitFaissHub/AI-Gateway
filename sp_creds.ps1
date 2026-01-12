$creds = @{
    appId = "ea94b4a9-81e5-475b-b520-88c40c02e9ec"
    password = "<REDACTED-PASSWORD>"
    tenant = "7237f4ea-aeb0-4bad-bef0-60c7bd5b9504"
}
$creds | ConvertTo-Json | Set-Content -Path "C:\sp_creds.json"
