<# DotNetData/Public/Common/PublicFunctions.ps1

Implementation:

   Anonymous ScriptBlock vs. foreach
      Anonymous ScriptBlock
         $list | % {
            $CallStackCount += 1
            $item = $_
            ...
         }
      Anonymous ScriptBlocks are frames
         PowerShell tracks script execution via CallStackFrame objects whenever a function, script file, or standalone { ... } ScriptBlock runs.
         In Get-PSCallStack / gcs, the ForEach-Object frame shows up with a Command / FunctionName of <ScriptBlock>.

      foreach ($item in $list) { ... }
         The braces { ... } are part of the language syntax rather than a separate ScriptBlock parameter passed to a cmdlet.
         In that case, Get-PSCallStack / gcs points directly to the outer function or script without an extra <ScriptBlock> frame in between.

Write-Error -ErrorRecord ...

   # [Management.Automation.ErrorRecord]::new([Exception] exception, [string] errorId, [Management.Automation.ErrorCategory] [Management.Automation.ErrorCategory]::ErrorCategory, [object] targetObject)
      [Management.Automation.ErrorRecord] $er = [Management.Automation.ErrorRecord]::new(
         [Exception]::new("EXCEPTION-MESSAGE"),
         'ERROR-ID',
         [Management.Automation.ErrorCategory]::ERROR-CATEGORY,
         'TARGET-OBJECT'
      )
   ## Write-Error -ErrorRecord <ErrorRecord> -RecommendedAction <string> -CategoryActivity <string> -CategoryReason <string> -CategoryTargetName <string> -CategoryTargetType <string>
      Write-Error -ErrorRecord $er -RecommendedAction 'RECOMMENDED-ACTION' -CategoryActivity 'CATEGORY-ACTIVITY' -CategoryReason 'CATEGORY-REASON' -CategoryTargetName 'TARGET-NAME' -CategoryTargetType 'TARGET-TYPE'

FUNCTION-NAME : EXCEPTION-MESSAGE
At d:\path\SCRIPT-NAME.ps1:SCRIPT-LINE-NUMBER char:SCRIPT-CHARACTER-NUMBER
+    LINE-OF-CODE
+        ~...~
    + CategoryInfo          : ERROR-CATEGORY: (TARGET-NAME:TARGET-TYPE) [Write-Error], CATEGORY-REASON
    + FullyQualifiedErrorId : ERROR-ID,FUNCTION-NAME
Not displayed: RECOMMENDED-ACTION, CATEGORY-ACTIVITY

   Write-Warning -Message "Type:                  $($ErrorRecord.GetType().FullName)"
   Write-Warning -Message "ToString():            $($ErrorRecord.ToString())"
   if ($null -ne $ErrorRecord.ErrorDetails) {
      Write-Warning -Message "ErrorDetails:          $($ErrorRecord.ErrorDetails)"
   }
   Write-Warning -Message "Exception:             $($ErrorRecord.Exception)"
   Write-Warning -Message "FullyQualifiedErrorId: $($ErrorRecord.FullyQualifiedErrorId)"
   if ($null -ne $ErrorRecord.PipelineIterationInfo) {
      Write-Warning -Message "PipelineIterationInfo: $($ErrorRecord.PipelineIterationInfo)"
   }
   Write-Warning -Message "ScriptStackTrace:      $($ErrorRecord.ScriptStackTrace)"
   if ($null -ne $ErrorRecord.TargetObject) {
      Write-Warning -Message "TargetObject:          $($ErrorRecord.TargetObject)"
   }

# InvocationInfo

   Write-Warning -Message 'InvocationInfo:'
   Write-Warning -Message "   BoundParameters:       $($ErrorRecord.InvocationInfo.BoundParameters)"
   Write-Warning -Message "   CommandOrigin:         $($ErrorRecord.InvocationInfo.CommandOrigin)"
   Write-Warning -Message "   DisplayScriptPosition: $($ErrorRecord.InvocationInfo.DisplayScriptPosition)"
   Write-Warning -Message "   ExpectingInput:        $($ErrorRecord.InvocationInfo.ExpectingInput)"
   Write-Warning -Message "   HistoryId:             $($ErrorRecord.InvocationInfo.HistoryId)"
   Write-Warning -Message "   InvocationName:        $($ErrorRecord.InvocationInfo.InvocationName)"
   Write-Warning -Message "   Line:                  $($ErrorRecord.InvocationInfo.Line)"
   Write-Warning -Message "   MyCommand:             $($ErrorRecord.InvocationInfo.MyCommand)"
   Write-Warning -Message "   MyCommand.Name:        $($ErrorRecord.InvocationInfo.MyCommand.Name)"
   Write-Warning -Message "   OffsetInLine:          $($ErrorRecord.InvocationInfo.OffsetInLine)"
   Write-Warning -Message "   PipelineLength:        $($ErrorRecord.InvocationInfo.PipelineLength)"
   Write-Warning -Message "   PipelinePosition:      $($ErrorRecord.InvocationInfo.PipelinePosition)"
   Write-Warning -Message "   PositionMessage:       $($ErrorRecord.InvocationInfo.PositionMessage)"
   Write-Warning -Message "   PSCommandPath:         $($ErrorRecord.InvocationInfo.PSCommandPath)"
   Write-Warning -Message "   PSScriptRoot:          $($ErrorRecord.InvocationInfo.PSScriptRoot)"
   Write-Warning -Message "   ScriptLineNumber:      $($ErrorRecord.InvocationInfo.ScriptLineNumber)"
   Write-Warning -Message "   ScriptName:            $($ErrorRecord.InvocationInfo.ScriptName)"
   Write-Warning -Message "   UnboundArguments:      $($ErrorRecord.InvocationInfo.UnboundArguments)"
#>


<# Find the absolute path of a specific DLL file

Define objects with pairs of parameters

(
   New-Object -TypeName 'PSObject' -Property @{
      PackageName = ...
      DllName = ...
   }
) | Get-PackageDll
#>
function Get-PackageDll {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([string[]])]
   Param (
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
      [string[]] $PackageName,
      [Parameter(Position = 1, Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
      [string[]] $DllName,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($PSEdition) {
         'Core' {
         # NuGet global-packages path (dotnet nuget locals global-packages --list)
            [string] $nugetBasePath = Join-Path $env:USERPROFILE -ChildPath '.nuget' | Join-Path -ChildPath 'packages'
         }
         'Desktop' {
            [string] $nugetBasePath = Join-Path $env:ProgramFiles -ChildPath 'PackageManagement' | Join-Path -ChildPath 'NuGet' | Join-Path -ChildPath 'Packages'
         }
         default {
         # Error Message with location in this module
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): PSEdition '${PSEdition}' not recognized"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            [string] $activity = "switch ('${PSEdition}')"
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
         }
      }
   }

   Process {
      for ($i = 0; $i -lt $PackageName.Count; $i++) {
         [string] $aPackageName = $PackageName[$i]
         [string] $aDllName = $DllName[$i]
#         [string] $packageDirPath = Join-Path -Path $nugetBasePath -ChildPath $aPackageName
         [string] $packageDirPath = $nugetBasePath
#         Write-Warning -Message "Searching '${packageDirPath}' for '${aDllName}'"
         [IO.FileInfo[]] $file = Get-ChildItem -Path $packageDirPath -Filter $aDllName -Recurse
         [IO.FileInfo] $file1 = $null
         $file | % {
            [IO.FileInfo] $f = $_
 # Desktop / Legacy
 # TO DO: Core
            if ($f.Directory.Name -eq 'netstandard2.0') {
               $file1 = $f
            }
         } # % $file
         if (-not $file1) { 
            throw "Required dependency package '${aPackageName}' is missing. Run `"Install-Package`" first." 
         }
         Write-Output -InputObject $file1.FullName
      } # for ($i ...)
   } # Process

   End {
   }

} # function Get-PackageDll


function Set-DotNetDataConfiguration {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataRowCollection])]
   Param(
      [Parameter(ParameterSetName = 'System', Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $System,
      [Parameter(ParameterSetName = 'User', Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $User,
      [Parameter(Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [ValidateSet( 'MySQL', 'Oracle', 'PostgreSQL', 'Redshift', 'SQLite' )]
      [string] $DBMS,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [ValidateSet( 'Desktop', 'Core' )]
      [string] $Edition,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )
   DynamicParam {

      [Management.Automation.RuntimeDefinedParameterDictionary] $paramDict = New-Object -TypeName 'Management.Automation.RuntimeDefinedParameterDictionary'
      [Collections.ObjectModel.Collection[System.Attribute]] $attribCollection = New-Object -TypeName 'Collections.ObjectModel.Collection[System.Attribute]'

      [Collections.Generic.Dictionary[[string], [Type]]] $paramNameTypeDict = New-Object -TypeName 'Collections.Generic.Dictionary[[string], [Type]]'

      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($DBMS) {

         'MySQL' {
            $paramNameTypeDict['DllPath'] = [string[]]
         }

         'Oracle' {
            $paramNameTypeDict['DllPath'] = [string[]]
         }

         'PostgreSQL' {
            $paramNameTypeDict['DllPath'] = [string[]]
         }

         'SQLite' {
            $paramNameTypeDict['DllPath'] = [string[]]
         }

         default {
         # Error Message with location in this module
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): DBMS '${DBMS}' not recognized"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            [string] $activity = "switch ('${DBMS}')"
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
         }

      } # switch ($DBMS)

      $paramNameTypeDict.Keys | % {
         [string] $paramName = $_
         [Type] $paramType = $paramNameTypeDict[$paramName]
         $attribCollection.Clear()
         [Management.Automation.ParameterAttribute] $attrib = New-Object -TypeName 'Management.Automation.ParameterAttribute'
         $attrib.ParameterSetName = '__AllParameterSets'
         $attrib.Mandatory = $true
         $attribCollection.Add($attrib)
         [Management.Automation.RuntimeDefinedParameter] $param = New-Object -TypeName 'Management.Automation.RuntimeDefinedParameter' ($paramName, $paramType, $attribCollection)
         $paramDict.Add($paramName, $param)
      }

      return $paramDict
   } # DynamicParam

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [string[]] $msgs = [string[]]::new(0)
      [string] $activity = [NullString]::Value

   }

   Process {

      [Boolean] $ok = $true

      [Boolean] $hasDllPath = $false

      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($DBMS) {

         'MySQL' {
            $hasDllPath = $true
         }

         'Oracle' {
            $hasDllPath = $true
         }

         'PostgreSQL' {
            $hasDllPath = $true
         }

         'SQLite' {
            $hasDllPath = $true
         }

         default {
         # Error Message with location in this module
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): DBMS '${DBMS}' not recognized"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            [string] $activity = "switch ('${DBMS}')"
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
         }

      } # switch ($DBMS)

      if ($hasDllPath) {
         [string[]] $DllPath = $PSBoundParameters['DllPath']
         $DllPath | % {
            [string] $aDllPath = $_

            [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ( -not ( Test-Path -LiteralPath $aDllPath ) ) {
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  "File '${aDllPath}' not found."
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               $activity = 'Set-DotNetDataConfiguration'
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -CategoryReason 'File not found' -CategoryActivity $activity -CategoryTargetName $aDllPath -CategoryTargetType 'File Path'
               $ok = $false
            }

         } # % $DllPath

         [Object] $obj = New-Object -TypeName 'PSObject' -Property @{
            DllPath = $DllPath
         }

      } # if ($hasDllPath)

      if ($ok) {
         if ($Edition) {
            [string] $configEdition = $Edition
         }
         else {
            [string] $configEdition = $PSEdition
         }
         Write-DotNetDataConfiguration -SystemOrUser $PSCmdlet.ParameterSetName -DBMS $DBMS -Edition $configEdition -InputObject $obj
      }

   }

   End {
   }

} # function Set-DotNetDataConfiguration


<# Set-DatabaseCredentials
#>

function Set-DatabaseCredentials {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   Param (
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [string] $Username,
      [Parameter(ParameterSetName = 'AddServer', Mandatory = $false, ValueFromPipeline = $true)]
      [string[]] $Server = [NullString]::Value,
      [Parameter(ParameterSetName = 'Delete', Mandatory = $false, ValueFromPipeline = $false)]
      [Switch] $Delete
   )

   Begin {

   # Read credentials file if it exists

      [string] $userProfile = $env:USERPROFILE
      if ($userProfile -eq 'C:\Users\Default') {
         [string] $whoami = whoami
         Write-Warning -Message "$($MyInvocation.MyCommand.Name): env:USERPROFILE should not be '$($userProfile)' env:USERNAME='$($env:USERNAME)' whoami = '${whoami}'", 'User''s profile might be missing.', "Start Command Prompt with `"Run as a different user`" using '$($env:USERDOMAIN)\$($env:USERNAME)' and run again while Command Prompt is still open to create the user`s profile."
      }
      [string] $credDirPath = Join-Path -Path $env:USERPROFILE -ChildPath 'Credentials'
      [string] $credFilePath = Join-Path -Path $credDirPath -ChildPath "${Username}.creds"
      [string] $jsonFilePath = Join-Path -Path $credDirPath -ChildPath "${Username}.json"

      [Collections.Generic.Dictionary[string, object]] $credDict = [Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
      if (Test-Path -LiteralPath $credFilePath -PathType 'Leaf') {
         [Collections.Hashtable] $credMapFromXML = Import-Clixml -LiteralPath $credFilePath
         foreach ($key in $credMapFromXML.Keys) {
            $credDict[$key] = $credMapFromXML[$key]
         }
      } # if ($exists)

   } # Begin

   Process {

   # Get password for each Server

      $Server | % {
         [string] $aServer = $_
         [Security.SecureString] $securePasswordString = Read-Host "Enter password for user '${Username}' on server '${aServer}' (no password deletes credentials for server):" -AsSecureString
         [Management.Automation.PSCredential] $cred = New-Object -TypeName 'Management.Automation.PSCredential' ($Username, $securePasswordString)
         $credDict[$aServer.ToLower()] = New-Object -TypeName 'PSObject' -Property @{
            Credential = $cred
            Username   = $Username
            Password   = ConvertFrom-SecureString -SecureString $securePasswordString
         }
      } # % $Server

   } # Process

   End {

   # Create the Credentials directory if it does not already exist

      if (-not (Test-Path -Path $credDirPath -PathType Container)) {
         New-Item -Path $credDirPath -ItemType 'Directory'
      }

   # Write the credentials files

      Export-Clixml -LiteralPath $credFilePath -InputObject $credDict -Encoding 'UTF8'
      ConvertTo-Json -InputObject $credDict | Out-File -FilePath $jsonFilePath -Encoding 'UTF8'

   } # End

} # function Set-DatabaseCredentials


<#
.EXAMPLE
   [DateTime] $startTime = Get-Date
   # ...
   [TimeSpan] $ts = New-TimeSpan -Start $startTime
   [string] $duration = Convert-TimeSpanToString $ts
#>

function Convert-TimeSpanToString {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([string[]])]
   Param (
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [TimeSpan[]] $TimeSpan
   )

   Begin {
   }

   Process {

      foreach ($ts in $TimeSpan) {

         [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {

            [int] $roundedMinutes = [Math]::Round($ts.TotalMinutes, 0, [System.MidpointRounding]::AwayFromZero)
            if ($roundedMinutes -ge 1440) {
               [int] $durationDays = [Math]::Floor($roundedMinutes / 1440.0)
               [int] $durationHours = [Math]::Floor($roundedMinutes / 60.0) - $durationDays * 24
               [int] $durationMinutes = $roundedMinutes - $durationDays * 1440 + $durationHours * 60
               if ($durationDays -eq 1) {
                  $pluralDays = ''
               }
               else {
                  $pluralDays = 's'
               }
               if ($durationHours -eq 1) {
                  $pluralHours = ''
               }
               else {
                  $pluralHours = 's'
               }
               if ($durationMinutes -eq 1) {
                  $pluralMinutes = ''
               }
               else {
                  $pluralMinutes = 's'
               }
               $duration = "${durationDays} day${pluralDays} ${durationHours} hour${pluralHours} ${durationMinutes} minute${pluralMinutes}"
            }
            elseif ($roundedMinutes -ge 60) {
               [int] $durationHours = [Math]::Floor($durationMinutes / 60)
               [int] $durationMinutes = $roundedMinutes - $durationHours * 60
               if ($durationHours -eq 1) {
                  $pluralHours = ''
               }
               else {
                  $pluralHours = 's'
               }
               if ($durationMinutes -eq 1) {
                  $pluralMinutes = ''
               }
               else {
                  $pluralMinutes = 's'
               }
               $duration = "${durationHours} hour${pluralHours} ${durationMinutes} minute${pluralMinutes}"
            }
            else {
               [Double] $durationSeconds = [Math]::Round($ts.TotalSeconds, 1, [System.MidpointRounding]::AwayFromZero)
               if ($durationSeconds -gt 60.0) {
                  [int] $durationMinutes = [Math]::Floor($durationSeconds / 60)
                  [Double] $durationSeconds = [Math]::Round($ts.TotalSeconds - $durationMinutes * 60.0, 1, [System.MidpointRounding]::AwayFromZero)
                  if ($durationMinutes -eq 1) {
                     $pluralMinutes = ''
                  }
                  else {
                     $pluralMinutes = 's'
                  }
                  if ($durationSeconds -eq 1.0) {
                     $pluralSeconds = ''
                  }
                  else {
                     $pluralSeconds = 's'
                  }
                  $duration = "${durationMinutes} minute${pluralMinutes} ${durationSeconds} second${pluralSeconds}"
               }
               else {
                  if ($durationSeconds -eq 1.0) {
                     $pluralSeconds = ''
                  }
                  else {
                     $pluralSeconds = 's'
                  }
                  $duration = "${durationSeconds} second${pluralSeconds}"
               }
            }

            Write-Output -InputObject $duration

         } # try
         catch {
            [Management.Automation.ErrorRecord] $er = $_
            [string[]] $msgs = @(
               Get-MessagesForError -ErrorRecord $er -Activity '[Math]::Round or [Math]::Floor'
               Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
            )
            Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
         } # catch

      }

   }

   End {
   }

} # function Convert-TimeSpanToString


function ConvertTo-SqlQuotedName {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([string])]
   Param(
      [Parameter(Position = 0, Mandatory = $false, ValueFromPipeline = $true)]
      [string[]] $Name
   ) # Param

   Begin {
   }

   Process {
      $Name | % {
         Write-Output -InputObject "[$($_ -replace ']', ']]')]"
      }
   }

   End {
   }

} # function ConvertTo-SqlQuotedName


function Get-DBMS {
   [CmdletBinding()]
   [OutputType([string])]
   param(
      [Parameter(Mandatory)]
      [object] $InputObject
   )

   [string] $dbms = [NullString]::Value
   [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($InputObject.GetType().FullName) {
      'Npgsql.NpgsqlDataAdapter' {
         $dbms = 'PostgreSQL'
      }
      'System.Data.SqlClient.SqlConnection' {
         $dbms = 'SQL Server'
      }
      'System.Data.SqlClient.SqlDataAdapter' {
         $dbms = 'SQL Server'
      }
      'System.Data.SQLite.SQLiteDataAdapter' {
         $dbms = 'SQLite'
      }
      default {
      # Error Message with location in this module
         [string[]] $msgs = @(
            "Type name '$($InputObject.GetType().FullName)' not recognized"
            Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
         )
         [string] $activity = "switch ('$($InputObject.GetType().FullName)')"
         Write-Error -Message ($msgs -join $([Environment]::NewLine)) -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
      }
   }
   Write-Output -InputObject $dbms

} # function Get-DBMS


function Get-DBMSWithVersion {
   [CmdletBinding()]
   [OutputType([string])]
   param(
      [Parameter(Mandatory)]
      [object] $InputObject
   )

   [string] $dbms = Get-DBMS -InputObject $InputObject
   [string] $version = [NullString]::Value
   [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($dbms) {
      'PostgreSQL' {
         $version = '???'
      }
      'SQL Server' {
         [version] $ssVersion = $conn.ServerVersion
         [string] $version = switch -Exact ("$($ssVersion.Major).$($ssVersion.Minor)") {
            '9.0' { '2005' }
            '10.0' { '2008' }
            '10.5' { '2008 R2' }
            '11.0' { '2012' }
            '12.0' { '2014' }
            '13.0' { '2016' }
            '14.0' { '2017' }
            '15.0' { '2019' }
            '16.0' { '2022' }
            '17.0' { '2025' }
            default {
            }
         } # switch
      }
      'SQLite' {
         $version = '???'
      }
      default {
      # Error Message with location in this module
         [string[]] $msgs = @(
            "DBMS '${dbms}' not recognized"
            Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
         )
         [string] $activity = "switch ('$($InputObject.GetType().FullName)')"
         Write-Error -Message ($msgs -join $([Environment]::NewLine)) -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
      }
   }
   Write-Output -InputObject "${dbms} ${version}"

} # function Get-DBMSWithVersion


function Get-DataSourceNameOrAddress {
   [CmdletBinding()]
   [OutputType([string])]
   param(
      [Parameter(Mandatory)]
      [object] $InputObject
   )

# Extract the connection object

   [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; $conn = switch ($InputObject.GetType().FullName) {
      'Npgsql.NpgsqlConnection'              { $InputObject }
      'Npgsql.NpgsqlDataAdapter'             { $InputObject.SelectCommand.Connection }
      'System.Data.SqlClient.SqlConnection'  { $InputObject }
      'System.Data.SqlClient.SqlDataAdapter' { $InputObject.SelectCommand.Connection }
      'System.Data.SQLite.SQLiteConnection'  { $InputObject }
      'System.Data.SQLite.SQLiteDataAdapter' { $InputObject.SelectCommand.Connection }
      default {
      # Error Message with location in this module
         [string[]] $msgs = @(
            "InputObject type '$($InputObject.GetType().FullName)' not recognized"
            Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
         )
         [string] $activity = "switch ('$($InputObject.GetType())')"
         Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
         [Type] $paramType = $null
         return $null
      }
   }

   $conn = switch ($conn.GetType().FullName) {
      'System.Data.SQLite.SQLiteConnection' {
      # for SQLite, extract the DataSource from the ConnectionString ($conn.DataSource is the file name without the path or ".db" extension)
         [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; [System.Data.SQLite.SQLiteConnectionStringBuilder] $csb = New-Object -TypeName 'System.Data.SQLite.SQLiteConnectionStringBuilder' ($conn.ConnectionString)
         [string] $dataSource = [NullString]::Value
         foreach ($key in $csb.Keys) {
            if ($key -eq 'datasource') {
               $dataSource = $csb[$key]
            }
         }
         if ($null -eq $dataSource) {
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): Did not find 'datasource' in SQLite Connection String $($conn.ConnectionString)"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            $csb.PSObject.Properties | % {
               Write-Warning -Message "         $($_.Name): $($_.Value)"
            }
         }
      }
      default {
         [string] $dataSource = $conn.DataSource
      }
   }

# Extract SQL Server instance name and/or port
# Examples:
#   server.domain.com\instance
#   server.domain.com,1433
#   10.1.2.3,1433

   [string] $pattern = '^(?<ServerNameOrAddress>[^\\,]+)(?<DelimAndInstanceName>[\\,].*)?$'
   if ($dataSource -match $pattern) {
      [string] $serverNameOrAddress = $Matches.ServerNameOrAddress
      if ($Matches.ContainsKey('DelimAndInstanceName')) {
         [string] $delimAndInstanceName = $Matches.DelimAndInstanceName
      }
      else {
         [string] $delimAndInstanceName = ''
      }
   }
   else {
      Write-Warning -Message "$($MyInvocation.MyCommand.Name): '${dataSource}' did not match '${pattern}'"
      [string] $serverNameOrAddress = $dataSource
      [string] $delimAndInstanceName = ''
   }

   $ipAddress = $null
   if ([Net.IPAddress]::TryParse($serverNameOrAddress, [ref]$ipAddress)) {
      if ($ipAddress.ToString() -eq $serverNameOrAddress) {
         return "${serverNameOrAddress}${delimAndInstanceName}"
      }
      else {
         return "${serverNameOrAddress}${delimAndInstanceName} ($($ipAddress.ToString())${delimAndInstanceName})"
      }
   }
   else {
      return "${serverNameOrAddress}${delimAndInstanceName}"
   }

} # function Get-DataSourceNameOrAddress


[int] $Script:nDataSets = 0

function New-DataSet {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.DataSet])]
   Param(
      [Parameter(Position = 0, Mandatory = $false, ValueFromPipeline = $true)]
      [string[]] $DataSetName = ( , [NullString]::Value )
   ) # Param

   Begin {
   }

   Process {

      $DataSetName | % {
         $dsname = $_

         if ($null -eq $dsname) {
            $Script:nDataSets += 1
            $dsname = "DataSet #${nDataSets}."
         }

         [Data.DataSet] $dataset = New-Object -TypeName 'Data.DataSet' ($dsname)
         Write-Output -InputObject $dataset

      }

   }

   End {
   }

} # function New-DataSet


<# If there are any parameters, all Connections must be the same type as for the first Connection #>

<# PgSqlType enumeration values:
   Row
   Array
   LargeObject
   Boolean
   ByteA
   BigInt
   SmallInt
   Int
   Text
   Json
   Xml
   Point
   LSeg
   Path
   Box
   Polygon
   Line
   CIdr
   Real
   Double
   Circle
   MacAddr8
   Money
   MacAddr
   Inet
   Char
   VarChar
   Date
   Time
   TimeStamp
   TimeStampTZ
   Interval
   TimeTZ
   Bit
   VarBit
   Numeric
   Uuid
   JsonB
   IntRange
   NumericRange
   TimeStampRange
   TimeStampTZRange
   DateRange
   BigIntRange
#>

function New-DataAdapter {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false)]
   [OutputType([Data.Common.DbDataAdapter[]])]
   Param(
      [Parameter(Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [string] $Query = [NullString]::Value,
      [Parameter(Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   ) # Param
   DynamicParam {

      [Management.Automation.RuntimeDefinedParameterDictionary] $paramDict = New-Object -TypeName 'Management.Automation.RuntimeDefinedParameterDictionary'
      [Collections.ObjectModel.Collection[System.Attribute]] $attribCollection = New-Object -TypeName 'Collections.ObjectModel.Collection[System.Attribute]'

   # Avoid: Cannot overwrite variable {name} because the variable has been optimized.
      [string[]] $msgs = [string[]]::new(0)
      [string] $activity = [NullString]::Value

      [string] $paramName = 'ParameterTypeDictionary'

      [Data.Common.DbConnection] $conn = $Connection[0]
      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($conn.GetType()) {
      # MySQL
         'MySql.Data.MySqlClient.MySqlConnection' {
            [Type] $paramType = [Collections.Generic.Dictionary[[string], [MySql.Data.MySqlClient.MySqlDbType]]]
         }
      # PostgreSQL
         'Devart.Data.PostgreSql.PgSqlConnection' {
            [Type] $paramType = [Collections.Generic.Dictionary[[string], [Devart.Data.PostgreSql.PgSqlType]]]
         }
         'Npgsql.NpgsqlConnection' {
            [Type] $paramType = [Collections.Generic.Dictionary[[string], [Data.DbType]]]
         }
      # SQL Server
         'System.Data.SqlClient.SqlConnection' {
            [Type] $paramType = [Collections.Generic.Dictionary[[string], [ValueTuple[[Data.SqlDbType], [int]]]]]
         }
      # SQLite
         'System.Data.SQLite.SQLiteConnection' {
            [Type] $paramType = [Collections.Generic.Dictionary[[string], [Data.DbType]]]
         }
         default {
         # Error Message with location in this module
            [string[]] $msgs = @(
               "Connection type '$($conn.GetType())' not recognized"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            [string] $activity = "switch ('$($conn.GetType())')"
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
            [Type] $paramType = $null
         }
      }

      if ($null -ne $paramType) {

         $attribCollection.Clear()
         [Management.Automation.ParameterAttribute] $attrib = New-Object -TypeName 'Management.Automation.ParameterAttribute'
         $attrib.ParameterSetName = '__AllParameterSets'
<#
         $attrib.Mandatory = $false
#>
         $attribCollection.Add($attrib)

         [Management.Automation.RuntimeDefinedParameter] $param = New-Object -TypeName 'Management.Automation.RuntimeDefinedParameter' ($paramName, $paramType, $attribCollection)

         $paramDict.Add($paramName, $param)

      }

      return $paramDict
   } # DynamicParam

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      $nNull = 0
      $nConn = 0

   }

   Process {

      $ParameterTypeDictionary = $PSBoundParameters['ParameterTypeDictionary']

      foreach ($conn in $Connection) {
         if ($null -eq $conn) {
            $nNull += 1
            $nConn += 1
         } # if ($null -eq $conn)
         else { # $null -ne $conn
            $nConn += 1

            [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; switch -Exact ($conn.GetType()) {
               'Devart.Data.PostgreSql.PgSqlConnection' {
                  $cmdClass = 'Devart.Data.PostgreSql.PgSqlCommand'
                  $daClass = 'Devart.Data.PostgreSql.PgSqlDataAdapter'
               }
               'MySql.Data.MySqlClient.MySqlConnection' {
                  $cmdClass = 'MySql.Data.MySqlClient.MySqlCommand'
                  $daClass = 'MySql.Data.MySqlClient.MySqlDataAdapter'
               }
               'Npgsql.NpgsqlConnection' {
                  $cmdClass = 'Npgsql.NpgsqlCommand'
                  $daClass = 'Npgsql.NpgsqlDataAdapter'
               }
               'System.Data.SqlClient.SqlConnection' {
                  $cmdClass = 'Data.SqlClient.SqlCommand'
                  $daClass = 'Data.SqlClient.SqlDataAdapter'
               }
               'System.Data.SQLite.SQLiteConnection' {
                  $cmdClass = 'System.Data.SQLite.SQLiteCommand'
                  $daClass = 'System.Data.SQLite.SQLiteDataAdapter'
               }
               default {
               # Error Message with location in this module
                  [string[]] $msgs = @(
                     "$($MyInvocation.MyCommand.Name): Connection type '$($conn.GetType())' not recognized"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  [string] $activity = "switch ('$($conn.GetType())')"
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
                  return $NULL
               }
            }

            $cmd = New-Object -TypeName $cmdClass
            $cmd.Connection = $conn
            $cmd.CommandType = [Data.CommandType]::Text
            $cmd.CommandText = $Query
            $cmd.CommandTimeout = $CommandTimeout
<# Exception setting "UpdateBatchSize": "Specified method is not supported."
            if ($cmd.PSObject.Properties.Name -contains 'UpdateBatchSize') {
               $cmd.UpdateBatchSize = 0 # unlimited
                  # requires .NET Framework 2.0 or later - https://docs.microsoft.com/en-us/dotnet/api/system.data.common.dbdataadapter.updatebatchsize?view=netframework-2.0
            }
#>

            if ($null -ne $ParameterTypeDictionary) {
               $ParameterTypeDictionary.Keys | % {
                  $key = $_
                  [void] $cmd.Parameters.Add($key, $ParameterTypeDictionary[$key])
               }
            }

            $da = New-Object -TypeName $daClass

            $da.SelectCommand = $cmd

<# Assigning to DbDataAdapter.UpdateBatchSize failed on PowerShell Version 4.8.10008
   in <ScriptBlock> at C:\Program Files\WindowsPowerShell\Modules\DotNetData\Public\Common\PublicFunctions.ps1: 764
   Exception setting "UpdateBatchSize": "Specified method is not supported."

            [int] $errorStartIndex = $Global:Error.Count
            [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
               $da.UpdateBatchSize = 0 # unlimited
                  # requires .NET Framework 2.0 or later - https://docs.microsoft.com/en-us/dotnet/api/system.data.common.dbdataadapter.updatebatchsize?view=netframework-2.0
                  # but fails on .NET Framework v4.8.03761
            } # try
            catch {
               [Management.Automation.ErrorRecord] $er = $_
               [string[]] $msgs = @(
                  Get-MessagesForError -ErrorRecord $er -Activity "[$($da.GetType().FullName)]."
                  "Assigning to DbDataAdapter.UpdateBatchSize failed on PowerShell Version $( ( Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' ).Version )"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               Write-Warning -Message (@( $msgs; $Global:Error[0..($Global:Error.Count - $errorStartIndex - 1)] ) -join "$([Environment]::NewLine)         ")
               Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
            } # catch
#>

            Write-Output -InputObject $da

         } # else ($null -ne $conn)

      } # % $Connection

   } # Process

   End {
      if ($nNull -gt 0) {
         $msgs = @(
            if ($nNull -lt $nConn) {
               "$($MyInvocation.MyCommand.Name): ${nNull} of ${nConn} connections are null"
            }
            elseif ($nConn -eq 1) {
               "$($MyInvocation.MyCommand.Name): Connection is null"
            }
            else {
               "$($MyInvocation.MyCommand.Name): All ${nConn} connections are null"
            }
            Get-CallStackFunctionAndLocation -CallStackCount $CallStackCount
         )
         Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
      }
   }

} # function New-DataAdapter


<# Data.CommandBehavior

   $reader = $cmd.ExecuteReader([System.Data.CommandBehavior]::SingleRow)

Default	0	
The query may return multiple result sets. Execution of the query may affect the database state. Default sets no CommandBehavior flags, so calling ExecuteReader(CommandBehavior.Default) is functionally equivalent to calling ExecuteReader().

SingleResult	1	
The query returns a single result set.

SchemaOnly	2	
The query returns column information only. When using SchemaOnly, the .NET Framework Data Provider for SQL Server precedes the statement being executed with SET FMTONLY ON.

KeyInfo	4	
The query returns column and primary key information. The provider appends extra columns to the result set for existing primary key and timestamp columns.

SingleRow	8	
The query is expected to return a single row of the first result set. Execution of the query may affect the database state. Some .NET data providers may, but are not required to, use this information to optimize the performance of the command. When you specify SingleRow with the ExecuteReader() method of the OleDbCommand object, the .NET Framework Data Provider for OLE DB performs binding using the OLE DB IRow interface if it is available. Otherwise, it uses the IRowset interface. If your SQL statement is expected to return only a single row, specifying SingleRow can also improve application performance. It is possible to specify SingleRow when executing queries that are expected to return multiple result sets. In that case, where both a multi-result set SQL query and single row are specified, the result returned will contain only the first row of the first result set. The other result sets of the query will not be returned.

SequentialAccess	16	
Provides a way for the DataReader to handle rows that contain columns with large binary values. Rather than loading the entire row, SequentialAccess enables the DataReader to load data as a stream. You can then use the GetBytes or GetChars method to specify a byte location to start the read operation, and a limited buffer size for the data being returned.

CloseConnection	32	
When the command is executed, the associated Connection object is closed when the associated DataReader object is closed.
#>


<# Get-Rows
   If DbDataAdapter parameter is included, returns the first result set.
   Example:
      [Data.DataRowCollection] $rows = Get-Rows -DataAdapter $da -DataSet $ds
         # if "[Data.DataRowCollection]" type is omitted, then "$rows" will be NULL if no rows are returned
      [Data.DataRowCollection] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex $i
#>

function Get-Rows {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false, ConfirmImpact = 'Medium')]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(ParameterSetName = 'OneDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [string] $DatabaseName = [NullString]::Value,
      [Parameter(ParameterSetName = 'ForEachDatabase', Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $ForEachDatabase,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'OptionalDataAdapter', Position = 0, Mandatory = $false, ValueFromPipeline = $true)]
      [Data.Common.DbDataAdapter[]] $DataAdapter = $NULL,
         # requires relational DbDataAdapter for *Command rather than generic DataAdapter
      [Parameter(ParameterSetName = 'OneDatabase', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OptionalDataAdapter', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Data.DataSet[]] $DataSet,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OptionalDataAdapter', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $DataSetIndex = 0,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 4, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OptionalDataAdapter', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(Mandatory = $true, ValueFromPipeline = $false)]
      [Management.Automation.CallStackFrame] $SQLStatementLocation,
      [int] $TableIndex = 0,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      [string[]] $msgs = [string[]]::new(0)
      [string] $activity = [NullString]::Value

      if ($PSBoundParameters.ContainsKey('DataAdapter')) {

         [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if (1, $DataAdapter.Count -notcontains $DataSet.Count) {
         # Error Message with location of calling statement
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): Number of DataSet elements ($($DataSet.Count)) must be 1 or match the number of DataAdapter elements ($($DataAdapter.Count))"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            $activity = 'Get-Rows using DataAdapter(s)'
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::InvalidArgument) -CategoryReason 'Invalid parameter' -CategoryActivity $activity -CategoryTargetName 'DataSet' -CategoryTargetType 'Parameter'
         }

         if ($DataSet.Count -eq 1) {
            $DataSet[0].Clear()
         }

      } # if ($PSBoundParameters.ContainsKey('DataAdapter'))

      [int] $nTables = 0

      [Data.DataRow[]] $dataRows = $null

   } # Begin

   Process {

      [Boolean] $ok = $true

      if ($PSBoundParameters.ContainsKey('DataAdapter')) {

         for ($i = 0; $i -lt $DataAdapter.Count; $i += 1) {
            $da = $DataAdapter[$i]

         # Each DataSet needs a unique name

            if ($DataSet.Count -eq 1) {
               $ds = $DataSet[0]
               $msgDataSet = 'DataSet'
            }
            else {
               $ds = $DataSet[$i]
               $msgDataSet = "DataSet[${i}]"
            }

            [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; [Data.Common.DbCommand] $cmd = $da.SelectCommand
            if ($null -eq $cmd) {
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): SelectCommand has not been set in DataAdapter"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               $activity = 'Get-Rows using DataAdapter(s)'
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::InvalidArgument) -CategoryReason 'Command not set' -CategoryActivity $activity -CategoryTargetName 'SelectCommand' -CategoryTargetType 'DataAdapter.Command'
            }

            [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($cmd.Connection.State -ne 'Open') {
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Connection to instance `"$($cmd.Connection.DataSource)`" is not 'Open'"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               $activity = 'Get-Rows using DataAdapter(s)'
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::ConnectionError) -CategoryReason 'Connection not Open' -CategoryActivity $activity -CategoryTargetName $cmd.Connection.DataSource -CategoryTargetType 'DataSource'
               if ($DataAdapter.Count -eq 1) {
                  [Boolean] $ok = $false
               }
# TO DO:       # else return data from other instances
            } # if ($cmd.Connection.State -ne 'Open')
            else { # $cmd.Connection.State -eq 'Open'

         # Change database after saving the original database name

               [string] $origDatabaseName = [NullString]::Value
               [string[]] $dbNames = , [NullString]::Value

               if ($ForEachDatabase -or $PSBoundParameters.ContainsKey('DatabaseName') -and $null -ne $DatabaseName) {
                  $origDatabaseName = $da.SelectCommand.Connection.Database
                  if ($ForEachDatabase) {
                     [Collections.Generic.List[PSObject]] $dbs = Get-Databases -Connection $da.SelectCommand.Connection
                     $unavailable_dbs = ($dbs | Where-Object { 1, 6 -contains $_.State })
                        # 1 - RESTORING, 6 - OFFLINE (below also)
                     $unavailable_dbs | % {
                        Write-Warning -Message "Data Source '$($cmd.Connection.DataSource)' Database '$($_.DatabaseName)' skipped due to State '$($_.State_Desc)'"
                     }
                     $dbNames = ($dbs | Where-Object { 1, 6 -notcontains $_.State }).DatabaseName
                  }
                  else {
                     $dbNames = , $DatabaseName
                  }
               }

               foreach ($dbName in $dbNames) { # [string] or $null

                  $nTables += 1
                  if ($null -eq $dbName) {
                     [string] $sourceTableName = "Source #${nTables}"
                  }
                  else {
                     [string] $sourceTableName = "Source #${nTables} for database '${dbName}'"
                     $da.SelectCommand.Connection.ChangeDatabase($dbName)
                  }

                  [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
$da.SelectCommand.Parameters | % {
   $param = $_
   Write-Warning -Message $param.GetType().FullName
   Write-Warning -Message "Parameter Name:  $($param.Name)"
   Write-Warning -Message "SQL Type:        $($param.SqlDbType)"
   Write-Warning -Message "Parameter Name:  $($param.ParameterType)"
   Write-Warning -Message "Value .NET Type: $($param.Value.GetType().FullName)"
   Write-Warning -Message "IsSet:           $($param.IsSet)"
   Write-Warning -Message "Value Content:   $($param.Value)"
   Write-Warning -Message "Attributes:      $($param.Attributes)"
}
                     [int] $nRows = $da.Fill($ds, $sourceTableName)
                        # nRows - number of rows in first DataTable
                  } # try
                  catch {
                  # ErrorRecord
                     [Management.Automation.ErrorRecord] $er = $_
                     [string] $dataSource = Get-DataSourceNameOrAddress -InputObject $da
                     [string[]] $msgs = @(
                        Get-MessagesForError -ErrorRecord $er -Activity "[$($da.GetType().FullName)].Fill()"
                        "DataSource: ${dataSource}"
                        "Database: $($da.SelectCommand.Connection.Database)"
                        "CommandTimeout: $($da.SelectCommand.CommandTimeout)"
                        "SQL Statement Location: $(Format-CallStackFrame -CallStackFrame $SQLStatementLocation)"
                        Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                     )
                     [string] $activity = 'DataAdapter.Fill'
                     Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                     Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                     [Boolean] $ok = $false
                  } # catch

               } # % $dbNames

            # Restore back to the original database

               if ($null -ne $origDatabaseName) {
                  $da.SelectCommand.Connection.ChangeDatabase($origDatabaseName)
               }

            } # else ($cmd.Connection.State -eq 'Open')

         } # for ($i ...)

      } # if ($PSBoundParameters.ContainsKey('DataAdapter'))

      if ($ok) {

         [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($DataSetIndex -ge $DataSet.Count) {
         # Error Message with location of calling statement
            [string[]] $msgs = @(
               "$($MyInvocation.MyCommand.Name): DataSetIndex ${DataSetIndex} not valid. DataSet.Count=$($DataSet.Count)"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            $activity = 'Get-Rows Dataset[${DataSetIndex}] Tables[${TableIndex}]'
            Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::InvalidArgument) -CategoryReason 'Command not set' -CategoryActivity $activity -CategoryTargetName 'SelectCommand' -CategoryTargetType 'DataAdapter.Command'
         } # if ($DataSetIndex -ge $DataSet.Count)
         else { # $DataSetIndex -lt $DataSet.Count
            [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($TableIndex -ge $DataSet[$DataSetIndex].Tables.Count) {
               if ($DataSet.Count -eq 1) {
                  [string] $msgDataSet = "DataSet"
               }
               else {
                  [string] $msgDataSet = "DataSet[${DataSetIndex}]"
               }
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): TableIndex ${TableIndex} not valid. ${msgDataSet}.Tables.Count=$($DataSet[$DataSetIndex].Tables.Count)"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               $activity = 'Get-Rows Dataset[${DataSetIndex}] Tables[${TableIndex}]'
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::InvalidArgument) -CategoryReason 'Command not set' -CategoryActivity $activity -CategoryTargetName 'SelectCommand' -CategoryTargetType 'DataAdapter.Command'
            }
            else {
               [Data.DataTable] $table = $Dataset[$DataSetIndex].Tables[$TableIndex]
               $dataRows = $table.Rows
            }
         } # else ($DataSetIndex -lt $DataSet.Count)

      } # if ($ok)

   } # Process

   End {

   # Return the rows
     # ", ..." returns a single-element array.
     # PowerShell unwraps only the outer array with zero (to null) or one element (to a single value).
     # This returns the [0] element as a single value, preserving the Data.DataRow[], even if it's empty.

      if ($null -eq $dataRows) {
         return , [Data.DataRow[]]::new(0)
      }
      else {
         return , $dataRows
      }

   } # End

} # function Get-Rows


function Get-OneRow {

   $reader = $cmd.ExecuteReader([System.Data.CommandBehavior]::SingleRow)

}


function Get-Scalar {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false, ConfirmImpact = 'Medium')]
   [OutputType([object[]])]
   Param(
      [Parameter(ParameterSetName = 'OneDatabase_SQLText', Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OneDatabase_StoredProcedure', Position = 0, Mandatory = $true, ValueFromPipeline = $false)]
      [string] $DatabaseName = [NullString]::Value,
      [Parameter(ParameterSetName = 'ForEachDatabase_SQLText', Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_StoredProcedure', Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $ForEachDatabase,
      [Parameter(ParameterSetName = 'OneDatabase_SQLText', Position = 1, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'OneDatabase_StoredProcedure', Position = 1, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'ForEachDatabase_SQLText', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'ForEachDatabase_StoredProcedure', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'CurrentDatabase_SQLText', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'CurrentDatabase_StoredProcedure', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Data.Common.DbConnection[]] $Connection,
      [Parameter(ParameterSetName = 'OneDatabase_SQLText', Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_SQLText', Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabaseDatabase_SQLText', Mandatory = $false, ValueFromPipeline = $false)]
      [Switch] $SQLText,
      [Parameter(ParameterSetName = 'OneDatabase_StoredProcedure', Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_StoredProcedure', Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabase_StoredProcedure', Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $StoredProcedure,
      [Parameter(ParameterSetName = 'OneDatabase_SQLText', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OneDatabase_StoredProcedure', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_SQLText', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_StoredProcedure', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabase_SQLText', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabase_StoredProcedure', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [string] $CommandText = [NullString]::Value,
      [Parameter(ParameterSetName = 'OneDatabase_SQLText', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'OneDatabase_StoredProcedure', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_SQLText', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase_StoredProcedure', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabase_SQLText', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'CurrentDatabase_StoredProcedure', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CommandTimeout = $Script:DefaultCommandTimeout,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [Management.Automation.CallStackFrame] $SQLStatementLocation = $NULL,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

   } # Begin

   Process {

      foreach ($conn in $Connection) {
         [Data.Common.DbCommand] $cmd = $conn.CreateCommand()

         switch -Exact ($PSCmdlet.ParameterSetName) {

            'OneDatabase_SQLText' {
               [Data.CommandType] $commandType = [Data.CommandType]::Text
            }

            'OneDatabase_StoredProcedure' {
               [Data.CommandType] $commandType = [Data.CommandType]::StoredProcedure
            }

            'ForEachDatabase_SQLText' {
               [Data.CommandType] $commandType = [Data.CommandType]::Text
            }

            'ForEachDatabase_StoredProcedure' {
               [Data.CommandType] $commandType = [Data.CommandType]::StoredProcedure
            }

            'CurrentDatabase_SQLText' {
               [Data.CommandType] $commandType = [Data.CommandType]::Text
            }

            'CurrentDatabase_StoredProcedure' {
               [Data.CommandType] $commandType = [Data.CommandType]::StoredProcedure
            }

            default {
            # Error Message with location in this module
               [String[]] $msgs = @(
                  "Unrecognized ParameterSetName '$($PSCmdlet.ParameterSetName)'"
                  Get-CallStackFunctionAndLocation -CallStackCount $CallStackCount
               )
               [String] $activity = "switch ('$($PSCmdlet.ParameterSetName)')"
               Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -Category ([Management.Automation.ErrorCategory]::NotImplemented) -CategoryReason 'Coding error in module!' -CategoryActivity $activity -CategoryTargetName $MyInvocation.MyCommand.Name -CategoryTargetType 'Module'
            }

         }

# TO DO: OneDatabase, ForEachDatabase

         $cmd.CommandType = $commandType
         $cmd.CommandText = $CommandText
         $cmd.CommandTimeout = $CommandTimeout

         Write-Output -InputObject $cmd.ExecuteScalar()

      } # % $Connection
   
   } # Process

   End {
   } # End

}


function Compare-DataFromTwoDataAdapters {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false, ConfirmImpact = 'Medium')]
   [OutputType([System.Void])]
   Param(
      [Parameter(ParameterSetName = 'OneDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [string] $DatabaseName = [NullString]::Value,
      [Parameter(ParameterSetName = 'ForEachDatabase', Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $ForEachDatabase,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, 2)]
      [Data.Common.DbDataAdapter[]] $DataAdapters,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [string[]] $MatchColumns,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 3, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [string[]] $CompareColumns,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 4, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [scriptblock] $WhenMatched,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 5, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 4, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 4, Mandatory = $false, ValueFromPipeline = $false)]
      [scriptblock] $WhenNotMatched,
      [Parameter(Mandatory = $true, ValueFromPipeline = $false)]
      [Management.Automation.CallStackFrame] $SQLStatementLocation,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      for ($j = 0; $j -lt $CompareColumns.Count; $j += 1) {
         [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($MatchColumns -contains $CompareColumns[$j]) {
         # Warning with location of calling statement
            [string[]] $msgs = @(
               "CompareColumns should not include '$($CompareColumns[${j}])' which is a MatchColumn"
               Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
            )
            Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
         }
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [Collections.Generic.List[Data.DataRow][]] $dataRowLists = (New-Object -TypeName 'Collections.Generic.List[Data.DataRow]'), (New-Object -TypeName 'Collections.Generic.List[Data.DataRow]')

   } # Begin

   Process {
      [int] $dai = -1
      foreach ($da in $DataAdapters) {
         $dai += 1

         $dataAdapterList.Add($da)
         [Data.DataSet] $ds = New-DataSet

         [hashtable] $params = @{}

         if ($PSBoundParameters.ContainsKey('DatabaseName')) {
             $params.DatabaseName = $DatabaseName
         }

         if ($PSBoundParameters.ContainsKey('ForEachDatabase')) {
             $params.ForEachDatabase = $ForEachDatabase
         }

         $params.DataAdapter = $da
         $params.DataSet = $ds
         $params.SQLStatementLocation = $SQLStatementLocation
         $params.CallStackCount = $CallStackCount

         [Data.DataRow[]] $rows = Get-Rows @params
         $dataRowLists[$dai].AddRange($rows)
         for ($i = 1; $i -lt $ds.Tables.Count; $i += 1) {
            [Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex $i -SQLStatementLocation $SQLStatementLocation -CallStackCount $CallStackCount
            $dataRowLists[$dai].AddRange($rows)
         }

      }
   } # Process

   End {

      [int] $i1 = 0
      [int] $i2 = 0

      [Data.DataRow] $row1 = $null
      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($dataRowLists[0].Count -gt 0) {
         $row1 = $dataRowLists[0][$i1]
      }
      else {
         [string[]] $msgs = @(
            "$($MyInvocation.MyCommand.Name): No rows in input #1 ($($DataAdapters[0].SelectCommand.Connection.DataSource))"
            Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
         )
         Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
      }

      [Data.DataRow] $row2 = $null
      [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($dataRowLists[1].Count -gt 0) {
         $row2 = $dataRowLists[1][$i2]
      }
      else {
         [string[]] $msgs = @(
            "$($MyInvocation.MyCommand.Name): No rows in input #2 ($($DataAdapters[1].SelectCommand.Connection.DataSource))"
            Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
         )
         Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
      }

      [Data.DataRow] $prev1 = $null
      [Data.DataRow] $prev2 = $null

      while ($i1 -lt $dataRowLists[0].Count -or $i2 -lt $dataRowLists[1].Count) {

      # Make sure input data is in the correct order - Input #1

         if ($i1 -gt 0 -and $i1 -lt $dataRowLists[0].Count) {
            [int] $c = 0
            for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1) {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($prev1[$MatchColumns[$j1]] -is [DBNull]) {
                  if ($row1[$MatchColumns[$j1]] -is [DBNull]) {
                     $c = 0
                  }
                  else {
                     $c = -1
                  }
               }
               else { # $prev1[$MatchColumns[$j1]] -isnot [DBNull]
                  if ($row1[$MatchColumns[$j1]] -is [DBNull]) {
                     $c = 1
                  }
                  else { # both MatchColumns -isnot [DBNull]
                     [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
                        $c = [StringComparer]::Ordinal.Compare($prev1[$MatchColumns[$j1]], $row1[$MatchColumns[$j1]])
                     } # try
                     catch {
                        [Management.Automation.ErrorRecord] $er = $_
                     # Error Message with location of calling statement
                        [string[]] $msgs = @(
                           Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare for match column '$($MatchColumns[$j1])'"
                           "Input #1 Row #${i1} ['$($MatchColumns[$j1])'] type is $($prev1[$MatchColumns[$j1]].GetType().FullName)"
                           "Input #1 Ro2 #$($i1+1) ['$($MatchColumns[$j1])'] type is $($row1[$MatchColumns[$j1]].GetType().FullName)"
                           Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                        )
                        Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                        Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                     } # catch
                  } # else (both MatchColumns -isnot [DBNull])
               }
            }
            if ($c -eq 0) {
            # Warning with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Input #1 ($($DataAdapters[0].SelectCommand.Connection.DataSource)) has duplicate match columns, rows ${i1} and $($i1+1)"
                  for ($j2 = 0; $j2 -lt $j1; $j2 += 1) {
                     "'$($MatchColumns[$j2])' [$($prev1[$MatchColumns[$j2]].GetType().FullName)] '$($prev1[$MatchColumns[$j2]])' = [$($row1[$MatchColumns[$j2]].GetType().FullName)] '$($row1[$MatchColumns[$j2]])'"
                  }
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            }
            elseif ($c -gt 0) {
            # Warning with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Input #1 ($($dataAdapterList[0].SelectCommand.Connection.DataSource)) is not in the correct order, rows ${i1} and $($i1+1)"
                  for ($j2 = 0; $j2 -lt $j1 - 1; $j2 += 1) {
                     "'$($MatchColumns[$j2])' [$($prev1[$MatchColumns[$j2]].GetType().FullName)] '$($prev1[$MatchColumns[$j2]])' = [$($row1[$MatchColumns[$j2]].GetType().FullName)] '$($row1[$MatchColumns[$j2]])'"
                  }
                  "'$($MatchColumns[$j1-1])' [$($prev1[$MatchColumns[$j1-1]].GetType().FullName)] '$($prev1[$MatchColumns[$j1-1]])' > [$($row1[$MatchColumns[$j1-1]].GetType().FullName)] '$($row1[$MatchColumns[$j1-1]])'"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            }
         }

      # Make sure input data is in the correct order - Input #2

         if ($i2 -gt 0 -and $i2 -lt $dataRowLists[1].Count) {
            [int] $c = 0
            for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1) {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($prev2[$MatchColumns[$j1]] -is [DBNull]) {
                  if ($row2[$MatchColumns[$j1]] -is [DBNull]) {
                     $c = 0
                  }
                  else {
                     $c = -1
                  }
               }
               else {
                  if ($row2[$MatchColumns[$j1]] -is [DBNull]) {
                     $c = 1
                  }
                  else { # both MatchColumns -isnot [DBNull]
                     [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
                        $c = [StringComparer]::Ordinal.Compare($prev2[$MatchColumns[$j1]], $row2[$MatchColumns[$j1]])
                     } # try
                     catch {
                        [Management.Automation.ErrorRecord] $er = $_
                     # Error Message with location of calling statement
                        [string[]] $msgs = @(
                           Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare`" for match column '$($MatchColumns[$j1])'"
                           "Input #2 Row #${i2} ['$($MatchColumns[$j1])'] type is $($prev2[$MatchColumns[$j1]].GetType().FullName)"
                           "Input #2 Row #$($i2+1) ['$($MatchColumns[$j1])'] type is $($row2[$MatchColumns[$j1]].GetType().FullName)"
                           Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                        )
                        Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                        Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                     } # catch
                  } # else (both MatchColumns -isnot [DBNull])
               }
            }
            if ($c -eq 0) {
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Input #2 ($($DataAdapters[1].SelectCommand.Connection.DataSource)) has duplicate match columns, rows ${i2} and $($i2+1)"
                  for ($j2 = 0; $j2 -lt $j1; $j2 += 1) {
                     "'$($MatchColumns[$j2])' [$($prev2[$MatchColumns[$j2]].GetType().FullName)] '$($prev2[$MatchColumns[$j2]])' = [$($row2[$MatchColumns[$j2]].GetType().FullName)] '$($row2[$MatchColumns[$j2]])'"
                  }
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            }
            elseif ($c -gt 0) {
            # Warning with location of calling statement
               [string[]] $msgs = @(
                  "$($MyInvocation.MyCommand.Name): Input #2 ($($DataAdapters[1].SelectCommand.Connection.DataSource)) is not in the correct order, rows ${i2} and $($i2+1)"
                  for ($j2 = 0; $j2 -lt $j1 - 1; $j2 += 1) {
                     "'$($MatchColumns[$j2])' [$($prev2[$MatchColumns[$j2]].GetType().FullName)] '$($prev2[$MatchColumns[$j2]])' = [$($row2[$MatchColumns[$j2]].GetType().FullName)] '$($row2[$MatchColumns[$j2]])'"
                  }
                  "'$($MatchColumns[$j1-1])' [$($prev2[$MatchColumns[$j1-1]].GetType().FullName)] '$($prev2[$MatchColumns[$j1-1]])' > [$($row2[$MatchColumns[$j1-1]].GetType().FullName)] '$($row2[$MatchColumns[$j1-1]])'"
                  Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            }
         }

         [int] $c = 0
         if ($i1 -ge $dataRowLists[0].Count) {
            $c = 1
         }
         elseif ($i2 -ge $dataRowLists[1].Count) {
            $c = -1
         }
         else { # $i1 -lt $dataRowLists[0].Count -and $i2 -lt $dataRowLists[1].Count

            for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1) {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($row1.Table.Columns.ColumnName -contains $MatchColumns[$j1]) {
                  if ($null -eq $row1) {
                     Write-Warning -Message "$($MyInvocation.MyCommand.Name): row1 is null for `$i1 = ${i1}"
                  }
                  if ($null -eq $row2) {
                     Write-Warning -Message "$($MyInvocation.MyCommand.Name): row2 is null for `$i2 = ${i2}"
                  }
                  if ($row1[$MatchColumns[$j1]] -is [DBNull]) {
                     if ($row2[$MatchColumns[$j1]] -is [DBNull]) {
                        $c = 0
                     }
                     else {
# TO DO: NULL matches anything
if (, 'hash' -contains $MatchColumns[$j1]) {
   Write-Warning -Message $row1[$MatchColumns[$j1]]
   Write-Warning -Message ($row1[$MatchColumns[$j1]] -is [DBNull])
   Write-Warning -Message $row2[$MatchColumns[$j1]]
   Write-Warning -Message ($row2[$MatchColumns[$j1]] -is [DBNull])
}
                        if (, 'hash' -contains $MatchColumns[$j1] -and ($row1[$MatchColumns[$j1]] -is [DBNull] -or $row2[$MatchColumns[$j1]] -is [DBNull])) {
                           $c = 0
                        }
                        else {
                           $c = -1
                        }
                     }
                  }
                  else { # both MatchColumns -isnot [DBNull]
                     if ($row1[$MatchColumns[$j1]] -is [DBNull]) {
                        $c = 1
                     }
                     else { # both MatchColumns -isnot [DBNull]
                     [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
                        $c = [StringComparer]::Ordinal.Compare($row1[$MatchColumns[$j1]], $row2[$MatchColumns[$j1]]);
                     } # try
                     catch {
                        [Management.Automation.ErrorRecord] $er = $_
                     # Error Message with location of calling statement
                        [string[]] $msgs = @(
                           Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare for match column '$($MatchColumns[$j1])'"
                           "Input #1 Row #$($i1 + 1)['$($MatchColumns[$j1])'] type is $($row1[$MatchColumns[$j1]].GetType().FullName)"
                           "Input #2 Row #$($i2 + 1)['$($MatchColumns[$j1])'] type is $($row2[$MatchColumns[$j1]].GetType().FullName)"
                           Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                        )
                        Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                        Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                     } # catch
                     } # else (both MatchColumns -isnot [DBNull])
                  }
               } # if ($row1.Table.Columns.ColumnName -contains $MatchColumns[$j1])
               else { # $row1.Table.Columns.ColumnName -notcontains $MatchColumns[$j1]
               # Error Message with location of calling statement
                  [string[]] $msgs = @(
                     "MatchColumn '$($MatchColumns[$j1])' is not a column in the rows provided"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  $activity = "[StringComparer]::Ordinal.Compare(row1['$($MatchColumns[$j1])', row2['$($MatchColumns[$j1])')"
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -CategoryReason 'Column not found' -CategoryActivity $activity -CategoryTargetName $MatchColumns[$j1] -CategoryTargetType 'Column Name'
                  return
               } # else ($row1.Table.Columns.ColumnName -notcontains $MatchColumns[$j1])
            } # for ($j1 ...)

         } # else ($i1 -le $dataRowLists[0].Count -and $i2 -le $dataRowLists[1].Count)

         [bool] $first1 = $true
         [bool] $first2 = $true
         [bool] $first3 = $true

         if ($c -lt 0) {

            [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
               $WhenNotMatched.InvokeReturnAsIs(1, $row1, $row2)
               $first1 = $false
            }
            catch {
               [Management.Automation.ErrorRecord] $er = $_
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  Get-MessagesForError -ErrorRecord $er -Activity '-WhenNotMatched callback'
                  'Callback: -WhenNotMatched for Input #1'
                  Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
               if ($first1) {
                  Write-Warning 'Terminating due to failure of first WhenNotMatched callback.'
                  return
               }
            }

            $prev1 = $row1
            $i1 += 1
            if ($i1 -lt $dataRowLists[0].Count) {
               $row1 = $dataRowLists[0][$i1]
            }

         }
         elseif ($c -gt 0) {

            [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
               $WhenNotMatched.InvokeReturnAsIs(2, $row2, $row1)
               $first2 = $false
            }
            catch {
               [Management.Automation.ErrorRecord] $er = $_
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  Get-MessagesForError -ErrorRecord $er -Activity '-WhenNotMatched callback'
                  'Callback: -WhenNotMatched for Input #2'
                  Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
               if ($first2) {
                  Write-Warning 'Terminating due to failure of first WhenNotMatched callback.'
                  return
               }
            }

            $prev2 = $row2
            $i2 += 1
            if ($i2 -lt $dataRowLists[1].Count) {
               $row2 = $dataRowLists[1][$i2]
            }

         }
         else {
         # Compare the CompareColumns
            [int] $same = 0
            [int] $diff = 0
            for ($j1 = 0; $j1 -lt $CompareColumns.Count; $j1 += 1) {
               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($row1.Table.Columns.ColumnName -contains $CompareColumns[$j1]) {
                  if ($row1[$CompareColumns[$j1]] -is [DBNull]) {
                     if ($row2[$CompareColumns[$j1]] -is [DBNull]) {
if ($row1 -contains 'external scripts enabled' -or $row2 -contains 'external scripts enabled') {
   Write-Warning -Message "Both '$($CompareColumns[$j1])' NULL"
}
                        $c = 0
                        $same += 1
                     } # if ($row2[$CompareColumns[$j1]] -is [DBNull])
                     else { # $row2[$CompareColumns[$j1]] -isnot [DBNull]
if ($row1 -contains 'external scripts enabled' -or $row2 -contains 'external scripts enabled') {
   Write-Warning -Message "Input #1 '$($CompareColumns[$j1])' NULL, Input #2 '$CompareColumns[$j1]' '$()'"
}
                        $c = -1
                        $diff += 1
                     } # else ($row2[$CompareColumns[$j1]] -isnot [DBNull])
                  } # if ($row1[$CompareColumns[$j1]] -is [DBNull])
                  else { # $row1[$CompareColumns[$j1]] -isnot [DBNull]
                     if ($row2[$CompareColumns[$j1]] -is [DBNull]) {
if ($row1 -contains 'external scripts enabled' -or $row2 -contains 'external scripts enabled') {
   Write-Warning -Message "Input #1 '$($CompareColumns[$j1])' '$()', Input #2 '$($CompareColumns[$j1])' NULL"
}
                        $c = 1
                        $diff += 1
                     } # if ($row2[$CompareColumns[$j1]] -is [DBNull])
                     else { # both CompareColumns -isnot [DBNull]
                        [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
#                           if ([StringComparer]::Ordinal.Compare($row1[$CompareColumns[$j1]], $row2[$CompareColumns[$j1]]) -eq 0) {
                           if ([System.Collections.StructuralComparisons]::StructuralComparer.Compare($row1[$CompareColumns[$j1]], $row2[$CompareColumns[$j1]]) -eq 0) {
if ($row1 -contains 'external scripts enabled' -or $row2 -contains 'external scripts enabled') {
   Write-Warning -Message "Input #1 '$($CompareColumns[$j1])' '$($row1[$CompareColumns[$j1]])', Input #2 '$($CompareColumns[$j1])' '$($row2[$CompareColumns[$j1]])' - SAME"
}
                              $same += 1
                           }
                           else {
if ($row1 -contains 'external scripts enabled' -or $row2 -contains 'external scripts enabled') {
   Write-Warning -Message "Input #1 '$($CompareColumns[$j1])' '$($row1[$CompareColumns[$j1]])', Input #2 '$($CompareColumns[$j1])' '$($row2[$CompareColumns[$j1]])' - DIFF"
}
                              $diff += 1
                           }
                        } # try
                        catch {
                           [Management.Automation.ErrorRecord] $er = $_
                        # Error Message with location of calling statement
                           [string[]] $msgs = @(
                              Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare for compare column '$($CompareColumns[$j1])'"
                              "Input #1 Row #$($i1+1) ['$($CompareColumns[$j1])'] type is $($row1[$CompareColumns[$j1]].GetType().FullName)"
                              "Input #2 Row #$($i2+1) ['$($CompareColumns[$j1])'] type is $($row2[$CompareColumns[$j1]].GetType().FullName)"
                              Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                           )
                           Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                           Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                        } # catch
                     } # else (both CompareColumns -isnot [DBNull])
                  } # else ($row1[$CompareColumns[$j1]] -isnot [DBNull])
               } # if ($row1.Table.Columns.ColumnName -contains $CompareColumns[$j1])
               else { # $row1.Table.Columns.ColumnName -notcontains $CompareColumns[$j1]
               # Error Message with location of calling statement
                  [string[]] $msgs = @(
                     "CompareColumn '$($CompareColumns[$j1])' is not a column in the rows provided"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  $activity = "[StringComparer]::Ordinal.Compare(row1['$($CompareColumns[$j1])', row2['$($CompareColumns[$j1])')"
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -CategoryReason 'Column not found' -CategoryActivity $activity -CategoryTargetName $CompareColumns[$j1] -CategoryTargetType 'Column Name'
if ($CompareColumns[$j1] -eq 'owner_server_principal_tenant_id') {
   Write-Warning -Message 'PF 1863'
   foreach ($colname in $row1.Table.Columns.ColumnName) {
      Write-Warning -Message $colname
   }
}
                  return
               } # else ($row1.Table.Columns.ColumnName -notcontains $CompareColumns[$j1])
            } # for ($j1 = 0; $j1 -lt $CompareColumns.Count; $j1 += 1)

            [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
               $WhenMatched.InvokeReturnAsIs($row1, $row2, $same, $diff)
               $first3 = $false
            }
            catch {
               [Management.Automation.ErrorRecord] $er = $_
            # Error Message with location of calling statement
               [string[]] $msgs = @(
                  Get-MessagesForError -ErrorRecord $er -Activity '-WhenMatched callback'
                  'Callback: -WhenMatched'
                  Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
               )
               Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
               if ($first3) {
                  Write-Warning 'Terminating due to failure of first WhenMatched callback.'
                  return
               }
            }

            $prev1 = $row1
            $prev2 = $row2
            $i1 += 1
            $i2 += 1
            if ($i1 -lt $dataRowLists[0].Count) {
               $row1 = $dataRowLists[0][$i1]
            }
            if ($i2 -lt $dataRowLists[1].Count) {
               $row2 = $dataRowLists[1][$i2]
            }
         }

      } # while ($i1 -lt $dataRowLists[0].Count -or $i2 -lt $dataRowLists[1].Count)

   } # End

} # function Compare-DataFromTwoConnections


function Compare-Data {
   [CmdletBinding(PositionalBinding = $false, SupportsShouldProcess = $false, ConfirmImpact = 'Medium')]
   [OutputType([Data.DataRow[]])]
   Param(
      [Parameter(ParameterSetName = 'OneDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [string] $DatabaseName = [NullString]::Value,
      [Parameter(ParameterSetName = 'ForEachDatabase', Mandatory = $true, ValueFromPipeline = $false)]
      [Switch] $ForEachDatabase,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 0, Mandatory = $true, ValueFromPipeline = $true)]
      [ValidateCount(2, [int]::MaxValue)]
      [Data.Common.DbDataAdapter[]] $DataAdapters,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 2, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 1, Mandatory = $true, ValueFromPipeline = $false)]
      [string[]] $MatchColumns,
      [Parameter(ParameterSetName = 'OneDatabase', Position = 3, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'ForEachDatabase', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [Parameter(ParameterSetName = 'DataAdapters', Position = 2, Mandatory = $false, ValueFromPipeline = $false)]
      [scriptblock] $WhenMatchesFound,
      [Parameter(Mandatory = $true, ValueFromPipeline = $false)]
      [Management.Automation.CallStackFrame] $SQLStatementLocation,
      [Parameter(Mandatory = $false, ValueFromPipeline = $false)]
      [int] $CallStackCount = -1
   )

   Begin {

      if ($CallStackCount -eq -1) {
         $CallStackCount = 2
      }
      else {
         $CallStackCount += 1
      }

      for ($j = 0; $j -lt $CompareColumns.Count; $j += 1) {
         if ($MatchColumns -contains $CompareColumns[$j]) {
         # Warning with location of calling statement
            [string[]] $msgs = @(
               "CompareColumns should not include '$($CompareColumn[${j}])' which is a MatchColumn"
               Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
            )
            Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
         }
      }

      [Collections.Generic.List[Data.Common.DbDataAdapter]] $dataAdapterList = New-Object -TypeName 'Collections.Generic.List[Data.Common.DbDataAdapter]'
      [Collections.Generic.List[Collections.Generic.List[Data.DataRow]]] $dataRowLists = New-Object -TypeName 'Collections.Generic.List[Collections.Generic.List[Data.DataRow]]'

      [Data.DataTable] $emptyTable = New-Object -TypeName 'Data.DataTable'
      [Data.DataRow] $emptyRow = $emptyTable.NewRow()

   } # Begin

   Process {
      foreach ($da in $DataAdapters) {

         $dataAdapterList.Add($da)
         [Data.DataSet] $ds = New-DataSet

         [hashtable] $params = @{}

         if ($PSBoundParameters.ContainsKey('DatabaseName')) {
             $params.DatabaseName = $DatabaseName
         }

         if ($PSBoundParameters.ContainsKey('ForEachDatabase')) {
             $params.ForEachDatabase = $ForEachDatabase
         }

#         $params.DatabaseName or $params.ForEachDatabase
         $params.DataAdapter = $da
         $params.DataSet = $ds
#         $params.DataSetIndex = 0
#         $params.TableIndex = 0
         $params.SQLStatementLocation = $SQLStatementLocation
         $params.CallStackCount = $CallStackCount

         [Data.DataRow[]] $rows = Get-Rows @params
         $dataRowLists.Add( ([Collections.Generic.List[Data.DataRow]] $dataRowList = (New-Object -TypeName 'Collections.Generic.List[Data.DataRow]') ) )
         $dataRowList.AddRange($rows)
         for ($i = 1; $i -lt $ds.Tables.Count; $i += 1) {
            [Data.DataRow[]] $rows = Get-Rows -DataSet $ds -DataSetIndex 0 -TableIndex $i -SQLStatementLocation $SQLStatementLocation -CallStackCount $CallStackCount
            $dataRowList.AddRange($rows)
         }

      } # foreach ($da in $DataAdapters)
   } # Process

   End {

      [int] $nDataAdapters = $dataAdapterList.Count
      [System.Diagnostics.Debug]::Assert($dataRowLists.Count -eq $dataAdapterList.Count, "dataRowLists.Count: $($dataRowLists.Count) -ne dataAdapterList.Count: $($dataAdapterList.Count)")
      [int[]] $is = , 0 * $nDataAdapters

      [Data.DataRow[]] $daRows = [Data.DataRow[]]::new($nDataAdapters)
      [Data.DataRow[]] $lowestRows = [Data.DataRow[]]::new($nDataAdapters)

      [bool] $hasRowsLeft = $false
      for ($i = 0; $i -lt $nDataAdapters; $i += 1) {
         if ($dataRowLists[$i].Count -gt 0) {
            $daRows[$i] = $dataRowLists[$i][$is[$i]]
            $hasRowsLeft = $true # at least one input has rows left
         }
         else {
            Write-Warning -Message "$($MyInvocation.MyCommand.Name): No rows in input #${i} ($($DataAdapters[0].SelectCommand.Connection.DataSource))"
            $daRows[$i] = $null
         }
      } # for

      [Data.DataRow[]] $prevs = , $null * $nDataAdapters
      [bool] $first = $true

      while ($hasRowsLeft) {

      # Make sure input data is in the correct order

         for ($i = 0; $i -lt $nDataAdapters; $i += 1) {

            if ($is[$i] -gt 0 -and $is[$i] -lt $dataRowLists[$i].Count) {
               [int] $c = 0
               for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1) {
                  [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($prevs[$i][$MatchColumns[$j1]] -is [DBNull]) {
                     if ($daRows[$i][$MatchColumns[$j1]] -is [DBNull]) {
                        $c = 0
                     }
                     else {
                        $c = -1
                     }
                  } # if ($prevs[$i][$MatchColumns[$j1]] -is [DBNull])
                  else { # $prevs[$i][$MatchColumns[$j1]] -isnot [DBNull]
                     if ($daRows[$i][$MatchColumns[$j1]] -is [DBNull]) {
                        $c = 1
                     }
                     else { # both MatchColumns -isnot [DBNull]
                        [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
                           $c = [StringComparer]::Ordinal.Compare($prevs[$i][$MatchColumns[$j1]], $daRows[$i][$MatchColumns[$j1]])
                        } # try
                        catch {
                           [Management.Automation.ErrorRecord] $er = $_
                        # Error Message with location of calling statement
                           [string[]] $msgs = @(
                              Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare for match column '$($MatchColumns[$j1])'"
                              "Input #$($i+1) Row #$($is[$i]) ['$($MatchColumns[$j1])'] type is $($prevs[$i][$MatchColumns[$j1]].GetType().FullName)"
                              "Input #$($i+1) Row #$($is[$i]+1) ['$($MatchColumns[$j1])'] type is $($daRows[$i][$MatchColumns[$j1]].GetType().FullName)"
                              Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                           )
                           Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                           Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                        } # catch
                     } # else (both MatchColumns -isnot [DBNull])
                  }
               }
               if ($c -eq 0) {
               # Warning with location of calling statement
                  [string[]] $msgs = @(
                     "$($MyInvocation.MyCommand.Name): Input #$($is[$i]) ($($DataAdapters[$i].SelectCommand.Connection.DataSource)) has duplicate match columns, rows $($is[$i]) and $($is[$i]+1)"
                     for ($j2 = 0; $j2 -lt $j1; $j2 += 1) {
                        "'$($MatchColumns[$j2])' [$($prevs[$i][$MatchColumns[$j2]].GetType().FullName)] '$($prevs[$i][$MatchColumns[$j2]])' = [$($daRows[$i][$MatchColumns[$j2]].GetType().FullName)] '$($daRows[$i][$MatchColumns[$j2]])'"
                     }
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               }
               elseif ($c -gt 0) {
               # Warning with location of calling statement
                  [string[]] $msgs = @(
                     "$($MyInvocation.MyCommand.Name): Input #$($is[$i]) ($($DataAdapters[$i].SelectCommand.Connection.DataSource)) is not in the correct order, rows $($is[$i]) and $($is[$i]+1)"
                     for ($j2 = 0; $j2 -lt $j1 - 1; $j2 += 1) {
                        "'$($MatchColumns[$j2])' [$($prevs[$i][$MatchColumns[$j2]].GetType().FullName)] '$($prevs[$i][$MatchColumns[$j2]])' = [$($daRows[$i][$MatchColumns[$j2]].GetType().FullName)] '$($daRows[$i][$MatchColumns[$j2]])'"
                     }
                     "'$($MatchColumns[$j1-1])' [$($prevs[$i][$MatchColumns[$j1-1]].GetType().FullName)] '$($prevs[$i][$MatchColumns[$j1-1]])' > [$($daRows[$i][$MatchColumns[$j1-1]].GetType().FullName)] '$($daRows[$i][$MatchColumns[$j1-1]])'"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
               }
            }

         } # for ($i ...)

      # Find the input(s) with the lowest value

         [bool[]] $isLowest = , $false * $nDataAdapters
         [bool] $lowestIsOutOfData = $false

         # Assume first input is lowest (so far)
         if ($is[0] -ge $dataRowLists[0].Count) {
            $lowestIsOutOfData = $true
         }
         [int] $lowest = 0
         $isLowest[0] = $true

         # Compare each of the other inputs to the lowest value so far

         for ($i = 1; $i -lt $nDataAdapters; $i += 1) {

            if ($is[$i] -lt $dataRowLists[$i].Count) {
            # not out of data
               if ($lowestIsOutOfData) {
               # NULL or non-NULL -lt out-of-data - NEW LOWEST
                  $lowestIsOutOfData = $false
                  $lowest = $i
                  for ($j = 0; $j -lt $i; $j += 1) {
                     $isLowest[$j] = $false
                  }
                  $isLowest[$i] = $true
               }
               else { # neither is out-of-data - compare MatchColumns to determine lowest

                  [int] $c = 0
                  for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1) {

               [Management.Automation.CallStackFrame] $csf0 = (gcs)[0]; if ($daRows[$i].Table.Columns.ColumnName -contains $MatchColumns[$j1]) {

                     if ($daRows[$i][$MatchColumns[$j1]] -is [DBNull]) {
                        if ($daRows[$lowest][$MatchColumns[$j1]] -isnot [DBNull]) {
                        # non-NULL -gt NULL
                           $c = 1
                        }
                        # else same as lowest MatchColumns[$j1] - both [DBNull]
                     } # if ($daRows[$i][$MatchColumns[$j1]] -is [DBNull])
                     else { # $daRows[$i][$MatchColumns[$j1]] -isnot [DBNull]
                        if ($daRows[$lowest][$MatchColumns[$j1]] -is [DBNull]) {
                        # NULL -lt non-NULL
                           $c = -1
                        } # if ($daRows[$lowest][$MatchColumns[$j1]] -is [DBNull])
                        else { # $daRows[$lowest][$MatchColumns[$j1]] -isnot [DBNull]
                        # neither is NULL - compare to determine lowest
                           [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
                              $c = [StringComparer]::Ordinal.Compare($daRows[$lowest][$MatchColumns[$j1]], $daRows[$i][$MatchColumns[$j1]]);
                           } # try
                           catch {
                              [Management.Automation.ErrorRecord] $er = $_
                           # Error Message with location of calling statement
                              [string[]] $msgs = @(
                                 Get-MessagesForError -ErrorRecord $er -Activity "[StringComparer]::Ordinal.Compare`" for match column '$($MatchColumns[$j1])'"
                                 "Input #$($lowest+1) Row # $($is[$lowest]) ['$($MatchColumns[$j1])'] type is $($daRows[$lowest][$MatchColumns[$j1]].GetType().FullName)"
                                 "Input #$($i+1) Row # $($is[$i]+1) ['$($MatchColumns[$j1])'] type is $($daRows[$i][$MatchColumns[$j1]].GetType().FullName)"
                                 Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
                              )
                              Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
                              Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
                           } # catch
                        } # else ($daRows[$lowest][$MatchColumns[$j1]] -isnot [DBNull])
                     } # else ($daRows[$i][$MatchColumns[$j1]] -isnot [DBNull])

               } # if ($daRows[$i].Table.Columns.ColumnName -contains $MatchColumns[$j1])
               else { # $daRows[$i].Table.Columns.ColumnName -notcontains $MatchColumns[$j1]
               # Error Message with location of calling statement
                  [string[]] $msgs = @(
                     "MatchColumn '$($MatchColumns[$j1])' is not a column in the rows provided"
                     Get-CallStackFunctionAndLocation -CallStackFrame $csf0 -CallStackCount $CallStackCount
                  )
                  $activity = "[StringComparer]::Ordinal.Compare(daRows[${i}]['$($MatchColumns[$j1])', row2['$($MatchColumns[$j1])')"
                  Write-Error -Message ($msgs -join "$([Environment]::NewLine)         ") -CategoryReason 'Column not found' -CategoryActivity $activity -CategoryTargetName $MatchColumns[$j1] -CategoryTargetType 'Column Name'
                  return
               } # else ($daRows[$i].Table.Columns.ColumnName -notcontains $MatchColumns[$j1])

                  } # for ($j1 = 0; $j1 -lt $MatchColumns.Count -and $c -eq 0; $j1 += 1)

                  if ($c -gt 0) {
                     $lowestIsOutOfData = $false
                     $lowest = $i
                     for ($j = 0; $j -lt $i; $j += 1) {
                        $isLowest[$j] = $false
                     }
                     $isLowest[$i] = $true
                  }
                  else {
                     $isLowest[$i] = $c -eq 0
                  }

               } # else (neither is out-of-data)
            } # if (-not out-of-data)
            # else out-of-data is never less than lowest (same as lowest if both out-of-data)

         } # for ($i ...)

      # Return an empty row where not lowest

         for ($i = 0; $i -lt $nDataAdapters; $i += 1) {
            if ($is[$i] -ge $dataRowLists[$i].Count) {
            # out of data
               $lowestRows[$i] = $emptyRow
            }
            elseif ($isLowest[$i]) {
               $lowestRows[$i] = $daRows[$i]
            }
            else {
               $lowestRows[$i] = $emptyRow
            }
         } # for ($i ...)

         [Management.Automation.CallStackFrame] $csfTry = (gcs)[0]; try {
            $WhenMatchesFound.InvokeReturnAsIs( (, $lowestRows) )
            $first = $false
         }
         catch {
            [Management.Automation.ErrorRecord] $er = $_
         # Error Message with location of calling statement
            [string[]] $msgs = @(
               Get-MessagesForError -ErrorRecord $er -Activity '-WhenMatchesFound callback'
               'Callback: -WhenMatchesFound'
               Get-CallStackFunctionAndLocation -CallStackFrame $csfTry -CallStackCount $CallStackCount
            )
            Write-Warning -Message ($msgs -join "$([Environment]::NewLine)         ")
            Write-Error -ErrorRecord $er -CategoryActivity $er.CategoryInfo.Activity -CategoryTargetName $er.CategoryInfo.TargetName -CategoryTargetType $er.CategoryInfo.TargetType
               if ($first) {
                  Write-Warning 'Terminating due to failure of first WhenMatchesFound callback.'
                  return
               }
         }

         $hasRowsLeft = $false
         for ($i = 0; $i -lt $nDataAdapters; $i += 1) {
            if ($isLowest[$i]) {
               $prevs[$i] = $daRows[$i]
               $is[$i] += 1
               if ($is[$i] -lt $dataRowLists[$i].Count) {
                  $daRows[$i] = $dataRowLists[$i][$is[$i]]
                  $hasRowsLeft = $true
               }
               else {
                  $daRows[$i] = $null
               }
            }
            elseif ($is[$i] -lt $dataRowLists[$i].Count) {
               $hasRowsLeft = $true
            }
         } # for ($i ...)

      } # while ($hasRowsLeft)

   } # End

} # function Compare-Data
