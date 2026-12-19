<#
  StudFor - one-click PostgreSQL setup for Windows (PowerShell).
  Creates the application role + database and loads schema and demo data.
  Run from the StudFor\database folder:   .\setup_database.ps1
  Requires psql.exe on PATH (it is in  C:\Program Files\PostgreSQL\<version>\bin).
#>
param(
  [string]$PgHost = "127.0.0.1",
  [int]$PgPort = 5432,
  [string]$AdminUser = "postgres",
  [string]$DbName = "studfor",
  [string]$AppUser = "studfor_app",
  [string]$AppPassword = "studfor_dev_pw"   # change this, then use the same value in api\.env
)
$ErrorActionPreference = "Stop"
$adminPw = Read-Host "Password of the PostgreSQL '$AdminUser' account" -AsSecureString
$env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($adminPw))

function Psql($db, $sql) { & psql -h $PgHost -p $PgPort -U $AdminUser -d $db -v ON_ERROR_STOP=1 -c $sql }

Write-Host "Creating role and database..." -ForegroundColor Cyan
$roleExists = & psql -h $PgHost -p $PgPort -U $AdminUser -d postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='$AppUser'"
if (-not $roleExists) { Psql "postgres" "CREATE ROLE $AppUser LOGIN PASSWORD '$AppPassword'" }
$dbExists = & psql -h $PgHost -p $PgPort -U $AdminUser -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$DbName'"
if (-not $dbExists) { Psql "postgres" "CREATE DATABASE $DbName OWNER $AppUser" }

Write-Host "Loading schema and demo data..." -ForegroundColor Cyan
$env:PGPASSWORD = $AppPassword
& psql -h $PgHost -p $PgPort -U $AppUser -d $DbName -v ON_ERROR_STOP=1 -f "$PSScriptRoot\studfor_full.sql"
Write-Host "Done. Database '$DbName' is ready." -ForegroundColor Green
