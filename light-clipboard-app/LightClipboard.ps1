Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"

$AppName = "LightClipboard"
$DataDir = Join-Path $env:APPDATA $AppName
$DataFile = Join-Path $DataDir "records.json"
$RetentionDays = 3

if (-not (Test-Path -LiteralPath $DataDir)) {
    New-Item -ItemType Directory -Path $DataDir | Out-Null
}

function New-ClipRecord {
    param(
        [Parameter(Mandatory = $true)][string]$Type,
        [Parameter(Mandatory = $true)][string]$Content,
        [string]$Note = ""
    )

    [PSCustomObject]@{
        Id        = [Guid]::NewGuid().ToString()
        Type      = $Type
        Content   = $Content
        Note      = $Note
        CreatedAt = (Get-Date).ToString("o")
        Pinned    = $false
    }
}

function Load-Records {
    if (-not (Test-Path -LiteralPath $DataFile)) {
        return @()
    }

    try {
        $loaded = Get-Content -LiteralPath $DataFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($null -eq $loaded) { return @() }
        return @($loaded)
    }
    catch {
        return @()
    }
}

function Save-Records {
    $script:Records |
        ConvertTo-Json -Depth 5 |
        Set-Content -LiteralPath $DataFile -Encoding UTF8
}

function Remove-ExpiredRecords {
    $cutoff = (Get-Date).AddDays(-$RetentionDays)
    $script:Records = @(
        $script:Records | Where-Object {
            if ($_.Pinned) { return $true }
            try {
                return ([DateTime]::Parse($_.CreatedAt) -ge $cutoff)
            }
            catch {
                return $true
            }
        }
    )
}

function Format-TimeLabel {
    param([string]$IsoTime)

    try {
        $time = [DateTime]::Parse($IsoTime)
        $today = (Get-Date).Date
        if ($time.Date -eq $today) {
            return "今天 " + $time.ToString("HH:mm")
        }
        if ($time.Date -eq $today.AddDays(-1)) {
            return "昨天 " + $time.ToString("HH:mm")
        }
        return $time.ToString("M月d日 HH:mm")
    }
    catch {
        return ""
    }
}

function Get-FilteredRecords {
    $keyword = $SearchBox.Text.Trim()
    $source = @($script:Records)

    if ($keyword.Length -gt 0) {
        $source = @(
            $source | Where-Object {
                ($_.Content -like "*$keyword*") -or ($_.Note -like "*$keyword*")
            }
        )
    }

    $pinned = @($source | Where-Object { $_.Pinned } | Sort-Object CreatedAt -Descending)
    $normal = @($source | Where-Object { -not $_.Pinned } | Sort-Object CreatedAt -Descending)
    return @($pinned + $normal)
}

function Show-Toast {
    param([string]$Message)

    $ToastText.Text = $Message
    $Toast.Visibility = "Visible"
    $script:ToastTimer.Stop()
    $script:ToastTimer.Start()
}

function Show-MainWindow {
    if ($Window.WindowState -eq "Minimized") {
        $Window.WindowState = "Normal"
    }

    $Window.Show()
    $Window.Activate() | Out-Null
    $Window.Topmost = $true
    $Window.Topmost = $false
}

function Hide-ToTray {
    $Window.Hide()
}

function Add-IconText {
    param(
        [System.Windows.Controls.Panel]$Parent,
        [string]$Text,
        [string]$Foreground = "#3A8DFF"
    )

    $badge = New-Object System.Windows.Controls.Border
    $badge.Width = 44
    $badge.Height = 44
    $badge.CornerRadius = 10
    $badge.Background = "#EDF5FF"
    $badge.BorderBrush = "#D8E4F3"
    $badge.BorderThickness = 1
    $badge.Margin = "0,0,14,0"

    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = $Text
    $label.FontSize = 24
    $label.FontWeight = "SemiBold"
    $label.Foreground = $Foreground
    $label.HorizontalAlignment = "Center"
    $label.VerticalAlignment = "Center"

    $badge.Child = $label
    [void]$Parent.Children.Add($badge)
}

function New-ActionButton {
    param(
        [string]$Text,
        [string]$RecordId,
        [string]$Action,
        [string]$Foreground = "#3F4B5F"
    )

    $button = New-Object System.Windows.Controls.Button
    $button.Content = $Text
    $button.Tag = "$Action|$RecordId"
    $button.Foreground = $Foreground
    $button.Background = "Transparent"
    $button.BorderThickness = 0
    $button.Padding = "8,6"
    $button.Margin = "4,0,0,0"
    $button.Cursor = "Hand"
    $button.FontSize = 14
    $button.Add_Click({
        $parts = $this.Tag -split "\|", 2
        Invoke-RecordAction -Action $parts[0] -RecordId $parts[1]
    })

    return $button
}

function Invoke-RecordAction {
    param(
        [string]$Action,
        [string]$RecordId
    )

    $record = $script:Records | Where-Object { $_.Id -eq $RecordId } | Select-Object -First 1
    if ($null -eq $record) { return }

    switch ($Action) {
        "copy" {
            [System.Windows.Clipboard]::SetText($record.Content)
            $script:LastClipboardText = $record.Content
            Show-Toast "已复制"
        }
        "pin" {
            $record.Pinned = -not [bool]$record.Pinned
            Save-Records
            Render-Records
        }
        "delete" {
            $answer = [System.Windows.MessageBox]::Show("确定删除这条记录吗？", "轻剪贴板", "YesNo", "Question")
            if ($answer -eq "Yes") {
                $script:Records = @($script:Records | Where-Object { $_.Id -ne $RecordId })
                Save-Records
                Render-Records
                Show-Toast "已删除"
            }
        }
    }
}

function New-RecordCard {
    param([object]$Record)

    $card = New-Object System.Windows.Controls.Border
    $card.Background = "#FFFFFF"
    $card.BorderBrush = "#E5EEF8"
    $card.BorderThickness = 1
    $card.CornerRadius = 14
    $card.Padding = "16,14"
    $card.Margin = "0,0,0,12"

    if ($Record.Pinned) {
        $card.Background = "#F7FBFF"
        $card.BorderBrush = "#CFE4FF"
    }

    $grid = New-Object System.Windows.Controls.Grid
    $grid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{ Width = "Auto" }))
    $grid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{ Width = "*" }))
    $grid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{ Width = "Auto" }))

    if ($Record.Type -eq "image") {
        Add-IconText -Parent $grid -Text "图"
    }
    else {
        Add-IconText -Parent $grid -Text "T"
    }

    $contentPanel = New-Object System.Windows.Controls.StackPanel
    $contentPanel.VerticalAlignment = "Center"
    [System.Windows.Controls.Grid]::SetColumn($contentPanel, 1)

    $title = New-Object System.Windows.Controls.TextBlock
    $title.Text = $Record.Content
    $title.FontSize = 17
    $title.LineHeight = 25
    $title.TextWrapping = "Wrap"
    $title.TextTrimming = "CharacterEllipsis"
    $title.MaxHeight = 54
    $title.Foreground = "#111827"
    $title.Margin = "0,0,0,8"
    [void]$contentPanel.Children.Add($title)

    if ($Record.Note -and $Record.Note.Trim().Length -gt 0) {
        $note = New-Object System.Windows.Controls.TextBlock
        $note.Text = $Record.Note
        $note.FontSize = 13
        $note.Foreground = "#6B7280"
        $note.Margin = "0,0,0,6"
        [void]$contentPanel.Children.Add($note)
    }

    $time = New-Object System.Windows.Controls.TextBlock
    $time.Text = Format-TimeLabel $Record.CreatedAt
    $time.FontSize = 13
    $time.Foreground = "#7B8495"
    [void]$contentPanel.Children.Add($time)

    [void]$grid.Children.Add($contentPanel)

    $actions = New-Object System.Windows.Controls.StackPanel
    $actions.Orientation = "Horizontal"
    $actions.VerticalAlignment = "Center"
    [System.Windows.Controls.Grid]::SetColumn($actions, 2)

    [void]$actions.Children.Add((New-ActionButton -Text "复制" -RecordId $Record.Id -Action "copy"))
    if ($Record.Pinned) {
        [void]$actions.Children.Add((New-ActionButton -Text "取消置顶" -RecordId $Record.Id -Action "pin" -Foreground "#3A8DFF"))
    }
    else {
        [void]$actions.Children.Add((New-ActionButton -Text "置顶" -RecordId $Record.Id -Action "pin"))
    }
    [void]$actions.Children.Add((New-ActionButton -Text "删除" -RecordId $Record.Id -Action "delete" -Foreground "#EF4444"))
    [void]$grid.Children.Add($actions)

    $card.Child = $grid
    return $card
}

function Render-Records {
    $ListPanel.Children.Clear()

    $filtered = @(Get-FilteredRecords)
    if ($filtered.Count -eq 0) {
        $empty = New-Object System.Windows.Controls.TextBlock
        $empty.Text = "没有找到相关内容"
        $empty.Foreground = "#7B8495"
        $empty.FontSize = 16
        $empty.HorizontalAlignment = "Center"
        $empty.Margin = "0,60,0,0"
        [void]$ListPanel.Children.Add($empty)
        return
    }

    $hasPinnedHeader = $false
    $hasRecentHeader = $false

    foreach ($record in $filtered) {
        if ($record.Pinned -and -not $hasPinnedHeader) {
            Add-SectionHeader -Text "置顶"
            $hasPinnedHeader = $true
        }

        if ((-not $record.Pinned) -and -not $hasRecentHeader) {
            Add-SectionHeader -Text "最近"
            $hasRecentHeader = $true
        }

        [void]$ListPanel.Children.Add((New-RecordCard -Record $record))
    }
}

function Add-SectionHeader {
    param([string]$Text)

    $header = New-Object System.Windows.Controls.TextBlock
    $header.Text = $Text
    $header.FontSize = 18
    $header.FontWeight = "SemiBold"
    $header.Foreground = "#3A8DFF"
    $header.Margin = "2,10,0,12"
    [void]$ListPanel.Children.Add($header)
}

function Watch-Clipboard {
    try {
        if ([System.Windows.Clipboard]::ContainsText()) {
            $text = [System.Windows.Clipboard]::GetText()
            if ([string]::IsNullOrWhiteSpace($text)) { return }
            if ($text -eq $script:LastClipboardText) { return }

            $latest = $script:Records | Select-Object -First 1
            if ($latest -and $latest.Type -eq "text" -and $latest.Content -eq $text) {
                $script:LastClipboardText = $text
                return
            }

            $script:LastClipboardText = $text
            $record = New-ClipRecord -Type "text" -Content $text
            $script:Records = @($record) + @($script:Records)
            Remove-ExpiredRecords
            Save-Records
            Render-Records
            return
        }

        if ([System.Windows.Clipboard]::ContainsImage()) {
            $marker = "检测到一张图片"
            if ($script:LastClipboardText -eq $marker) { return }
            $script:LastClipboardText = $marker
            $record = New-ClipRecord -Type "image" -Content $marker -Note "图片缩略图和备注搜索将在下一步完善"
            $script:Records = @($record) + @($script:Records)
            Remove-ExpiredRecords
            Save-Records
            Render-Records
        }
    }
    catch {
    }
}

$xaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="轻剪贴板"
    Width="520"
    Height="720"
    MinWidth="440"
    MinHeight="560"
    WindowStartupLocation="CenterScreen"
    Background="#F6FAFF"
    FontFamily="Microsoft YaHei UI"
    ResizeMode="CanResize">
    <Window.Resources>
        <DropShadowEffect x:Key="SoftShadow" BlurRadius="28" ShadowDepth="8" Opacity="0.16" Color="#1F2937"/>
    </Window.Resources>

    <Border Margin="16" CornerRadius="26" Background="#F8FCFF" BorderBrush="#D8E4F3" BorderThickness="1" Effect="{StaticResource SoftShadow}">
        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <Grid Grid.Row="0" Margin="24,22,24,18">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel Orientation="Horizontal" Grid.Column="0">
                    <Border Width="46" Height="46" CornerRadius="13" Background="#3A8DFF" Margin="0,0,13,0">
                        <TextBlock Text="剪" Foreground="White" FontSize="22" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock Text="轻剪贴板" FontSize="28" FontWeight="Bold" Foreground="#111827"/>
                        <TextBlock Text="后台记录中" FontSize="12" Foreground="#22C55E" Margin="1,3,0,0"/>
                    </StackPanel>
                </StackPanel>

                <Button x:Name="CloseButton" Grid.Column="1" Content="最小化" Width="66" Height="34" Margin="12,6,0,0" Background="#EFF6FF" Foreground="#3F4B5F" BorderBrush="#D7E4F5" BorderThickness="1"/>

                <Border Grid.Row="1" Grid.ColumnSpan="2" Height="52" Margin="0,20,0,0" CornerRadius="16" Background="White" BorderBrush="#D3DEEC" BorderThickness="1">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <TextBlock Text="搜索" Grid.Column="0" Foreground="#748197" FontSize="15" VerticalAlignment="Center" Margin="16,0,10,0"/>
                        <TextBox x:Name="SearchBox" Grid.Column="1" BorderThickness="0" Background="Transparent" FontSize="18" Foreground="#111827" VerticalContentAlignment="Center" Padding="0,0,16,0"/>
                    </Grid>
                </Border>
            </Grid>

            <ScrollViewer Grid.Row="1" Padding="24,0,24,0" VerticalScrollBarVisibility="Auto">
                <StackPanel x:Name="ListPanel"/>
            </ScrollViewer>

            <Border Grid.Row="2" Height="64" Background="#EEF7FF" BorderBrush="#E5EEF8" BorderThickness="0,1,0,0" CornerRadius="0,0,26,26">
                <Grid Margin="24,0">
                    <TextBlock Text="保存 3 天 · 置顶内容永不过期" Foreground="#6B7280" FontSize="15" VerticalAlignment="Center"/>
                </Grid>
            </Border>

            <Border x:Name="Toast" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,82" CornerRadius="18" Background="#DD1F2937" Padding="16,8">
                <TextBlock x:Name="ToastText" Foreground="White" FontSize="14"/>
            </Border>
        </Grid>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$Window = [Windows.Markup.XamlReader]::Load($reader)

$SearchBox = $Window.FindName("SearchBox")
$ListPanel = $Window.FindName("ListPanel")
$Toast = $Window.FindName("Toast")
$ToastText = $Window.FindName("ToastText")
$CloseButton = $Window.FindName("CloseButton")

$script:Records = @(Load-Records)
Remove-ExpiredRecords
$script:LastClipboardText = ""
$script:IsExplicitExit = $false

$script:ToastTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ToastTimer.Interval = [TimeSpan]::FromMilliseconds(1500)
$script:ToastTimer.Add_Tick({
    $Toast.Visibility = "Collapsed"
    $script:ToastTimer.Stop()
})

$SearchBox.Add_TextChanged({ Render-Records })
$CloseButton.Add_Click({ Hide-ToTray })

$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$notifyIcon.Text = "轻剪贴板 - 后台记录中"
$notifyIcon.Icon = [System.Drawing.SystemIcons]::Application
$notifyIcon.Visible = $true

$trayMenu = New-Object System.Windows.Forms.ContextMenuStrip
$openMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$openMenuItem.Text = "打开轻剪贴板"
$exitMenuItem = New-Object System.Windows.Forms.ToolStripMenuItem
$exitMenuItem.Text = "退出"
[void]$trayMenu.Items.Add($openMenuItem)
[void]$trayMenu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
[void]$trayMenu.Items.Add($exitMenuItem)
$notifyIcon.ContextMenuStrip = $trayMenu

$openMenuItem.Add_Click({
    $Window.Dispatcher.Invoke([Action]{ Show-MainWindow })
})

$exitMenuItem.Add_Click({
    $Window.Dispatcher.Invoke([Action]{
        $script:IsExplicitExit = $true
        Save-Records
        $notifyIcon.Visible = $false
        $notifyIcon.Dispose()
        $Window.Close()
    })
})

$notifyIcon.Add_MouseClick({
    param($sender, $eventArgs)

    if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $Window.Dispatcher.Invoke([Action]{ Show-MainWindow })
    }
})

$watchTimer = New-Object System.Windows.Threading.DispatcherTimer
$watchTimer.Interval = [TimeSpan]::FromMilliseconds(700)
$watchTimer.Add_Tick({ Watch-Clipboard })
$watchTimer.Start()

$Window.Add_Closing([System.ComponentModel.CancelEventHandler]{
    param($sender, $eventArgs)

    if (-not $script:IsExplicitExit) {
        $eventArgs.Cancel = $true
        Hide-ToTray
        return
    }

    Save-Records
    $watchTimer.Stop()

    if ($notifyIcon) {
        $notifyIcon.Visible = $false
        $notifyIcon.Dispose()
    }
})

$Window.Add_Closed({
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
})

Render-Records
$Window.Show()
[System.Windows.Threading.Dispatcher]::Run()
