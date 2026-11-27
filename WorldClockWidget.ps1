# Виджет мировых часов для Windows 11
# v6.3: «Переместить город» в контекстном меню — порядок строк
#       меняется на лету и сохраняется в clock_settings.json

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { $env:TEMP }
$logFile = Join-Path $scriptDir 'widget_log.txt'
$script:ConfigPath = Join-Path $scriptDir 'clock_settings.json'

function Log-Message {
    param([string]$Text)
    "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Text" | Out-File -FilePath $logFile -Append -Encoding UTF8
}

# Каталог часовых поясов Windows
$script:TzCatalog = @(
    @{ Name = 'Санкт-Петербург / Москва (UTC+3)';    Id = 'Russian Standard Time' },
    @{ Name = 'Калининград (UTC+2)';                 Id = 'Kaliningrad Standard Time' },
    @{ Name = 'Минск (UTC+3)';                       Id = 'Belarus Standard Time' },
    @{ Name = 'Киев, Кишинёв (UTC+2/3)';             Id = 'E. Europe Standard Time' },
    @{ Name = 'Самара, Ижевск (UTC+4)';              Id = 'Samara Standard Time' },
    @{ Name = 'Екатеринбург, Тюмень, Уфа (UTC+5)';   Id = 'Ekaterinburg Standard Time' },
    @{ Name = 'Душанбе, Ташкент (UTC+5)';            Id = 'West Asia Standard Time' },
    @{ Name = 'Бишкек, Астана, Дакка (UTC+6)';       Id = 'Central Asia Standard Time' },
    @{ Name = 'Омск (UTC+6)';                        Id = 'N. Central Asia Standard Time' },
    @{ Name = 'Новосибирск (UTC+7)';                 Id = 'Novosibirsk Standard Time' },
    @{ Name = 'Красноярск (UTC+7)';                  Id = 'Krasnoyarsk Standard Time' },
    @{ Name = 'Иркутск (UTC+8)';                     Id = 'Irkutsk Standard Time' },
    @{ Name = 'Якутск (UTC+9)';                      Id = 'Yakutsk Standard Time' },
    @{ Name = 'Владивосток (UTC+10)';                Id = 'Vladivostok Standard Time' },
    @{ Name = 'Магадан (UTC+11)';                    Id = 'Magadan Standard Time' },
    @{ Name = 'Камчатка (UTC+12)';                   Id = 'Kamchatka Standard Time' },
    @{ Name = 'Баку (UTC+4)';                        Id = 'Azerbaijan Standard Time' },
    @{ Name = 'Ереван (UTC+4)';                      Id = 'Armenia Standard Time' },
    @{ Name = 'Тбилиси (UTC+4)';                     Id = 'Georgian Standard Time' },
    @{ Name = 'Дубай (UTC+4)';                       Id = 'Arabian Standard Time' },
    @{ Name = 'Тегеран (UTC+3:30)';                  Id = 'Iran Standard Time' },
    @{ Name = 'Карачи, Исламабад (UTC+5)';           Id = 'Pakistan Standard Time' },
    @{ Name = 'Дели (UTC+5:30)';                     Id = 'India Standard Time' },
    @{ Name = 'Катманду (UTC+5:45)';                 Id = 'Nepal Standard Time' },
    @{ Name = 'Бангкок, Ханой (UTC+7)';              Id = 'SE Asia Standard Time' },
    @{ Name = 'Пекин, Гонконг (UTC+8)';              Id = 'China Standard Time' },
    @{ Name = 'Сингапур (UTC+8)';                    Id = 'Singapore Standard Time' },
    @{ Name = 'Токио (UTC+9)';                       Id = 'Tokyo Standard Time' },
    @{ Name = 'Сеул (UTC+9)';                        Id = 'Korea Standard Time' },
    @{ Name = 'Перт (UTC+8)';                        Id = 'W. Australia Standard Time' },
    @{ Name = 'Сидней (UTC+10)';                     Id = 'AUS Eastern Standard Time' },
    @{ Name = 'Окленд (UTC+12)';                     Id = 'New Zealand Standard Time' },
    @{ Name = 'Стамбул (UTC+3)';                     Id = 'Turkey Standard Time' },
    @{ Name = 'Тель-Авив (UTC+2/3)';                 Id = 'Israel Standard Time' },
    @{ Name = 'Каир (UTC+2)';                        Id = 'Egypt Standard Time' },
    @{ Name = 'Лондон (UTC+0/1)';                    Id = 'GMT Standard Time' },
    @{ Name = 'Берлин, Париж, Рим (UTC+1/2)';        Id = 'W. Europe Standard Time' },
    @{ Name = 'Прага, Варшава, Будапешт (UTC+1/2)';  Id = 'Central Europe Standard Time' },
    @{ Name = 'Нью-Йорк, Торонто (UTC-5/-4)';        Id = 'Eastern Standard Time' },
    @{ Name = 'Чикаго (UTC-6/-5)';                   Id = 'Central Standard Time' },
    @{ Name = 'Денвер (UTC-7/-6)';                   Id = 'Mountain Standard Time' },
    @{ Name = 'Лос-Анджелес (UTC-8/-7)';             Id = 'Pacific Standard Time' },
    @{ Name = 'Анкоридж (UTC-9/-8)';                 Id = 'Alaska Standard Time' },
    @{ Name = 'Гонолулу (UTC-10)';                   Id = 'Hawaii-Aleutian Standard Time' },
    @{ Name = 'Сан-Паулу (UTC-3)';                   Id = 'E. South America Standard Time' },
    @{ Name = 'Буэнос-Айрес (UTC-3)';                Id = 'Argentina Standard Time' }
)
$script:TzCatalog = @($script:TzCatalog | Sort-Object { $_.Name })

$script:DaysRu = @{ Sunday='вс'; Monday='пн'; Tuesday='вт'; Wednesday='ср'; Thursday='чт'; Friday='пт'; Saturday='сб' }

$script:Zones = [System.Collections.ArrayList]@()
$script:OpacityLevel = 0.85
$script:SavedLeft = $null
$script:SavedTop = $null
$script:lbl = @{}      # время
$script:lblDate = @{}  # дата
$script:window = $null

try {

    # ---------- Настройки ----------

    function Load-Config {
        if (Test-Path $script:ConfigPath) {
            try {
                $cfg = Get-Content -LiteralPath $script:ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($cfg.Opacity) {
                    $script:OpacityLevel = [Math]::Max(0.3, [Math]::Min(1.0, [double]$cfg.Opacity))
                }
                if ($cfg.Left) { $script:SavedLeft = [double]$cfg.Left }
                if ($cfg.Top)  { $script:SavedTop  = [double]$cfg.Top }
                if ($cfg.Zones) {
                    foreach ($z in @($cfg.Zones)) {
                        if (-not $z.Name -or -not $z.Id) { continue }
                        [void]$script:Zones.Add(@{
                            Name = [string]$z.Name
                            Id   = [string]$z.Id
                            FallbackHours = [double]($z.FallbackHours)
                        })
                    }
                }
            } catch {
                Log-Message "Не удалось прочитать настройки: $($_.Exception.Message)"
            }
        }
        if ($script:Zones.Count -eq 0) {
            foreach ($z in @(
                @{ Name = 'Санкт-Петербург'; Id = 'Russian Standard Time';      FallbackHours = 3 },
                @{ Name = 'Тюмень';          Id = 'Ekaterinburg Standard Time'; FallbackHours = 5 },
                @{ Name = 'Бишкек';          Id = 'Central Asia Standard Time'; FallbackHours = 6 },
                @{ Name = 'Душанбе';         Id = 'West Asia Standard Time';    FallbackHours = 5 }
            )) { [void]$script:Zones.Add($z) }
        }
    }

    function Save-Config {
        try {
            $zonesArr = @()
            foreach ($z in $script:Zones) {
                $zonesArr += [PSCustomObject]@{
                    Name = [string]$z.Name
                    Id   = [string]$z.Id
                    FallbackHours = [double]($z.FallbackHours)
                }
            }
            $obj = [PSCustomObject]@{
                Zones   = $zonesArr
                Opacity = [double]$script:OpacityLevel
                Left    = [double]$script:window.Left
                Top     = [double]$script:window.Top
            }
            $obj | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $script:ConfigPath -Encoding UTF8
        } catch {
            Log-Message "Не удалось сохранить настройки: $($_.Exception.Message)"
        }
    }

    function Get-OffsetHours {
        param([string]$Id)
        try {
            $tz = [System.TimeZoneInfo]::FindSystemTimeZoneById($Id)
            return [Math]::Round($tz.GetUtcOffset([DateTime]::UtcNow).TotalHours, 2)
        } catch { return 0 }
    }

    Load-Config

    # ---------- Окно виджета ----------

    [xml]$xaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="WorldClock" Width="320" SizeToContent="Height"
    WindowStyle="None" ResizeMode="NoResize" ShowInTaskbar="False"
    Topmost="True" AllowsTransparency="True" Background="Transparent"
    Opacity="0.85" WindowStartupLocation="Manual">
    <Window.ContextMenu>
        <ContextMenu/>
    </Window.ContextMenu>
    <Border CornerRadius="12" Background="#E6121218" BorderBrush="#3A3A4A" BorderThickness="1">
        <StackPanel Name="ZonesPanel" Margin="0,4,0,6"/>
    </Border>
</Window>
"@

    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $script:window = [Windows.Markup.XamlReader]::Load($reader)
    $panel = $script:window.FindName('ZonesPanel')

    # Построение списка городов: время | дата | название, разделители на Border
    function Build-Zones {
        $panel.Children.Clear()
        $script:lbl = @{}
        $script:lblDate = @{}
        for ($i = 0; $i -lt $script:Zones.Count; $i++) {
            $z = $script:Zones[$i]

            $grid = New-Object System.Windows.Controls.Grid
            $grid.Background = [System.Windows.Media.Brushes]::Transparent

            # Колонка 1: время (растягивается)
            $col1 = New-Object System.Windows.Controls.ColumnDefinition
            $col1.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
            # Колонка 2: дата
            $col2 = New-Object System.Windows.Controls.ColumnDefinition
            $col2.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Auto)
            # Колонка 3: название города
            $col3 = New-Object System.Windows.Controls.ColumnDefinition
            $col3.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Auto)
            [void]$grid.ColumnDefinitions.Add($col1)
            [void]$grid.ColumnDefinitions.Add($col2)
            [void]$grid.ColumnDefinitions.Add($col3)

            # Время
            $t = New-Object System.Windows.Controls.TextBlock
            $t.FontSize = 20
            $t.FontWeight = 'SemiBold'
            $t.Foreground = [System.Windows.Media.Brushes]::White
            $t.VerticalAlignment = 'Center'
            $t.Margin = '14,4,8,4'
            [void]$grid.Children.Add($t)
            [System.Windows.Controls.Grid]::SetColumn($t, 0)
            $script:lbl[$i] = $t

            # Дата
            $d = New-Object System.Windows.Controls.TextBlock
            $d.FontSize = 13
            $d.Foreground = New-Object System.Windows.Media.SolidColorBrush(
                [System.Windows.Media.ColorConverter]::ConvertFromString('#9A9AB2'))
            $d.VerticalAlignment = 'Center'
            $d.Margin = '0,4,8,4'
            [void]$grid.Children.Add($d)
            [System.Windows.Controls.Grid]::SetColumn($d, 1)
            $script:lblDate[$i] = $d

            # Название города
            $c = New-Object System.Windows.Controls.TextBlock
            $c.FontSize = 14
            $c.Foreground = New-Object System.Windows.Media.SolidColorBrush(
                [System.Windows.Media.ColorConverter]::ConvertFromString('#C9C9DE'))
            $c.VerticalAlignment = 'Center'
            $c.Margin = '0,4,14,4'
            $c.Text = $z.Name
            [void]$grid.Children.Add($c)
            [System.Windows.Controls.Grid]::SetColumn($c, 2)

            [void]$panel.Children.Add($grid)

            if ($i -lt $script:Zones.Count - 1) {
                $sep = New-Object System.Windows.Controls.Border
                $sep.Height = 1
                $sep.Margin = '14,1,14,1'
                $sep.Background = New-Object System.Windows.Media.SolidColorBrush(
                    [System.Windows.Media.ColorConverter]::ConvertFromString('#2A2A36'))
                [void]$panel.Children.Add($sep)
            }
        }
        Update-Clock
    }

    function Get-ZoneTime {
        param($Zone)
        try {
            $tz = [System.TimeZoneInfo]::FindSystemTimeZoneById($Zone.Id)
            return [System.TimeZoneInfo]::ConvertTime([DateTime]::UtcNow, $tz)
        } catch {
            return [DateTime]::UtcNow.AddHours($Zone.FallbackHours)
        }
    }

    function Update-Clock {
        for ($i = 0; $i -lt $script:Zones.Count; $i++) {
            try {
                $t   = Get-ZoneTime $script:Zones[$i]
                $dow = $script:DaysRu[[string]$t.DayOfWeek]
                $script:lbl[$i].Text = '{0:HH:mm}' -f $t
                $script:lblDate[$i].Text = '{1} {0:dd.MM}' -f $t, $dow
            } catch {
                if ($script:lbl[$i])     { $script:lbl[$i].Text = '--:--' }
                if ($script:lblDate[$i]) { $script:lblDate[$i].Text = '--.--' }
            }
        }
    }

    # Перестановка двух строк местами
    function Move-Zone {
        param([int]$Index, [int]$Offset)
        $newIndex = $Index + $Offset
        if ($newIndex -lt 0 -or $newIndex -ge $script:Zones.Count) { return }
        $tmp = $script:Zones[$Index]
        $script:Zones[$Index] = $script:Zones[$newIndex]
        $script:Zones[$newIndex] = $tmp
        Build-Zones
        Build-Menu
        Save-Config
    }

    # ---------- Контекстное меню ----------

    function Build-Menu {
        $menu = $script:window.ContextMenu
        $menu.Items.Clear()

        $miAdd = New-Object System.Windows.Controls.MenuItem
        $miAdd.Header = 'Добавить город…'
        $miAdd.Add_Click({
            $newZone = Show-ZoneDialog
            if ($newZone) {
                [void]$script:Zones.Add($newZone)
                Build-Zones
                Build-Menu
                Save-Config
            }
        })
        [void]$menu.Items.Add($miAdd)

        $miEdit = New-Object System.Windows.Controls.MenuItem
        $miEdit.Header = 'Изменить город'
        for ($i = 0; $i -lt $script:Zones.Count; $i++) {
            $mi = New-Object System.Windows.Controls.MenuItem
            $mi.Header = $script:Zones[$i].Name
            $mi.Tag = $i
            $mi.Add_Click({
                $idx = [int]$this.Tag
                $newZone = Show-ZoneDialog -Zone $script:Zones[$idx]
                if ($newZone) {
                    $script:Zones[$idx] = $newZone
                    Build-Zones
                    Build-Menu
                    Save-Config
                }
            })
            [void]$miEdit.Items.Add($mi)
        }
        [void]$menu.Items.Add($miEdit)

        # Перемещение городов вверх/вниз
        $miMove = New-Object System.Windows.Controls.MenuItem
        $miMove.Header = 'Переместить город'
        for ($i = 0; $i -lt $script:Zones.Count; $i++) {
            $miCity = New-Object System.Windows.Controls.MenuItem
            $miCity.Header = $script:Zones[$i].Name

            $miUp = New-Object System.Windows.Controls.MenuItem
            $miUp.Header = '▲ Вверх'
            $miUp.Tag = $i
            if ($i -eq 0) { $miUp.IsEnabled = $false }
            $miUp.Add_Click({ Move-Zone ([int]$this.Tag) -1 })
            [void]$miCity.Items.Add($miUp)

            $miDown = New-Object System.Windows.Controls.MenuItem
            $miDown.Header = '▼ Вниз'
            $miDown.Tag = $i
            if ($i -eq $script:Zones.Count - 1) { $miDown.IsEnabled = $false }
            $miDown.Add_Click({ Move-Zone ([int]$this.Tag) 1 })
            [void]$miCity.Items.Add($miDown)

            [void]$miMove.Items.Add($miCity)
        }
        [void]$menu.Items.Add($miMove)

        $miDel = New-Object System.Windows.Controls.MenuItem
        $miDel.Header = 'Удалить город'
        for ($i = 0; $i -lt $script:Zones.Count; $i++) {
            $mi = New-Object System.Windows.Controls.MenuItem
            $mi.Header = $script:Zones[$i].Name
            $mi.Tag = $i
            $mi.Add_Click({
                if ($script:Zones.Count -le 1) {
                    Log-Message 'Попытка удалить последний город — отклонено'
                    return
                }
                [void]$script:Zones.RemoveAt([int]$this.Tag)
                Build-Zones
                Build-Menu
                Save-Config
            })
            [void]$miDel.Items.Add($mi)
        }
        [void]$menu.Items.Add($miDel)

        [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))

        $miClose = New-Object System.Windows.Controls.MenuItem
        $miClose.Header = 'Закрыть'
        $miClose.Add_Click({ $script:window.Close() })
        [void]$menu.Items.Add($miClose)
    }

    # ---------- Диалог добавления / изменения города ----------

    function Show-ZoneDialog {
        param($Zone)  # если передан существующий город — режим редактирования

        $dlg = New-Object System.Windows.Window
        if ($Zone) { $dlg.Title = 'Изменить город' } else { $dlg.Title = 'Добавить город' }
        $dlg.Width = 380
        $dlg.SizeToContent = 'Height'
        $dlg.WindowStartupLocation = 'CenterScreen'
        $dlg.ResizeMode = 'NoResize'
        $dlg.Background = New-Object System.Windows.Media.SolidColorBrush(
            [System.Windows.Media.ColorConverter]::ConvertFromString('#121218'))

        $stack = New-Object System.Windows.Controls.StackPanel
        $stack.Margin = '16'

        $l1 = New-Object System.Windows.Controls.TextBlock
        $l1.Text = 'Название города:'
        $l1.Foreground = [System.Windows.Media.Brushes]::White
        $l1.Margin = '0,0,0,6'
        [void]$stack.Children.Add($l1)

        $txt = New-Object System.Windows.Controls.TextBox
        $txt.Margin = '0,0,0,14'
        if ($Zone) { $txt.Text = [string]$Zone.Name }
        [void]$stack.Children.Add($txt)

        $l2 = New-Object System.Windows.Controls.TextBlock
        $l2.Text = 'Часовой пояс:'
        $l2.Foreground = [System.Windows.Media.Brushes]::White
        $l2.Margin = '0,0,0,6'
        [void]$stack.Children.Add($l2)

        $cmb = New-Object System.Windows.Controls.ComboBox
        $cmb.Margin = '0,0,0,18'
        foreach ($tz in $script:TzCatalog) { [void]$cmb.Items.Add($tz.Name) }
        if ($Zone) {
            for ($j = 0; $j -lt $script:TzCatalog.Count; $j++) {
                if ($script:TzCatalog[$j].Id -eq $Zone.Id) { $cmb.SelectedIndex = $j; break }
            }
        }
        [void]$stack.Children.Add($cmb)

        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.HorizontalAlignment = 'Right'

        $btnOk = New-Object System.Windows.Controls.Button
        $btnOk.Content = if ($Zone) { 'Сохранить' } else { 'Добавить' }
        $btnOk.Width = 100
        $btnOk.Margin = '0,0,10,0'
        $btnOk.IsDefault = $true
        $btnOk.Add_Click({
            if ([string]::IsNullOrWhiteSpace($txt.Text) -or $null -eq $cmb.SelectedItem) { return }
            $dlg.DialogResult = $true
            $dlg.Close()
        })
        [void]$row.Children.Add($btnOk)

        $btnCancel = New-Object System.Windows.Controls.Button
        $btnCancel.Content = 'Отмена'
        $btnCancel.Width = 100
        $btnCancel.IsCancel = $true
        [void]$row.Children.Add($btnCancel)

        [void]$stack.Children.Add($row)
        $dlg.Content = $stack

        if ($dlg.ShowDialog()) {
            $tzName = [string]$cmb.SelectedItem
            $tzId = ($script:TzCatalog | Where-Object { $_.Name -eq $tzName } | Select-Object -First 1).Id
            return @{
                Name = $txt.Text.Trim()
                Id = $tzId
                FallbackHours = (Get-OffsetHours $tzId)
            }
        }
        return $null
    }

    # ---------- Запуск ----------

    Build-Zones
    Build-Menu

    # Позиция: из настроек или правый верхний угол
    $wa = [System.Windows.SystemParameters]::WorkArea
    if ($null -ne $script:SavedLeft) {
        $script:window.Left = $script:SavedLeft
        $script:window.Top  = $script:SavedTop
    } else {
        $script:window.Left = $wa.Right - $script:window.Width - 24
        $script:window.Top  = $wa.Top + 24
    }
    $script:window.Opacity = $script:OpacityLevel

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds(1)
    $timer.Add_Tick({ Update-Clock })
    $timer.Start()

    $script:window.Add_MouseLeftButtonDown({
        if ($_.ChangedButton -eq 'Left') { $script:window.DragMove() }
    })

    $script:window.Add_MouseWheel({
        $o = $script:window.Opacity + [Math]::Sign($_.Delta) * 0.05
        $script:OpacityLevel = [Math]::Max(0.3, [Math]::Min(1.0, $o))
        $script:window.Opacity = $script:OpacityLevel
        Save-Config
    })

    $script:window.Add_Closing({ Save-Config })

    Log-Message 'Виджет успешно запущен'
    [void]$script:window.ShowDialog()
}
catch {
    Log-Message "ОШИБКА: $($_.Exception.Message)"
    if ($_.ScriptStackTrace) { Log-Message "Стек: $($_.ScriptStackTrace)" }
}
