# Island for Orca - Windows helper (WPF). Speaks the same JSON Lines protocol as the macOS
# helper over stdio: hello -> ready, then summary/upsert/remove/groups/history/config/ping/reset.
# Renders a pill at the top center of the primary screen; click expands the list panel.
# v1 scope: display + jump + dismiss + footer actions. Peeks, detail view and typed answers stay macOS-only.
# Event handlers only touch $this/$args and script-scope state: function locals are not captured.
$ErrorActionPreference = 'Stop'
try { # whole-script guard: any failure -> stderr (bridge logs it) + exit 1
try {
  Add-Type -AssemblyName PresentationFramework
  Add-Type -AssemblyName PresentationCore
  Add-Type -AssemblyName WindowsBase
  Add-Type -AssemblyName System.Xaml
} catch { [Console]::Error.WriteLine("island: Add-Type failed: $_"); exit 1 }

[Console]::InputEncoding  = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$C = @{
  bg = '#0B0B0C'; panel = '#0F0F11'; card = '#1B1B1F'; cardHover = '#232328'; stroke = '#26262B'
  orange = '#F97316'; yellow = '#FCBD00'; green = '#34C759'; red = '#FF5A5F'; amber = '#FFB020'
  text = '#ECECEF'; dim = '#8A8A90'; dimmer = '#55555B'; track = '#33333A'
}
$groupColors = @('#7CB3FF', '#B48CFF', '#5FD4A0', '#F2A25C', '#FF8FA3', '#6FD6E8', '#E4C465', '#C0C8FF')

$S = @{
  items     = @{}       # id -> item object (from upsert)
  groups    = @()       # current groups message
  history   = @()       # finished rows (done tab)
  summary   = $null     # { blocked, working, unreadDone, unreadFailed, total, finished }
  mode      = 'project'
  config    = @{}
  expanded  = $false
  powerMenu = $false
}

function BR([string]$hex) { New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString($hex)) }
function TH($a) { New-Object System.Windows.Thickness -ArgumentList $a }  # callers pass comma-lists, which arrive as one array

function TXT([string]$text, [double]$size, [string]$color, [bool]$bold = $false) {
  $t = New-Object System.Windows.Controls.TextBlock
  $t.Text = $text; $t.FontSize = $size; $t.Foreground = BR $color
  if ($bold) { $t.FontWeight = [System.Windows.FontWeights]::Bold }
  $t
}

# One shared rotating transform: every spinner on the island spins in sync.
$spin = New-Object System.Windows.Media.RotateTransform
$spin.CenterX = 7; $spin.CenterY = 7

function New-Spinner {
  $g = New-Object System.Windows.Controls.Grid
  $g.Width = 14; $g.Height = 14
  $track = New-Object System.Windows.Shapes.Path
  $track.Stroke = BR $C.track; $track.StrokeThickness = 2
  $geo = New-Object System.Windows.Media.EllipseGeometry
  $geo.Center = New-Object System.Windows.Point -ArgumentList 7, 7
  $geo.RadiusX = 5; $geo.RadiusY = 5
  $track.Data = $geo
  $arc = New-Object System.Windows.Shapes.Path
  $arc.Stroke = BR $C.yellow; $arc.StrokeThickness = 2
  $arc.StrokeStartLineCap = 'Round'; $arc.StrokeEndLineCap = 'Round'
  $fig = New-Object System.Windows.Media.PathFigure
  $fig.StartPoint = New-Object System.Windows.Point -ArgumentList 7, 2
  $seg = New-Object System.Windows.Media.ArcSegment
  $seg.Point = New-Object System.Windows.Point -ArgumentList 2, 7
  $seg.Size = New-Object System.Windows.Size -ArgumentList 5, 5
  $seg.IsLargeArc = $false; $seg.SweepDirection = 'Clockwise'
  $fig.Segments.Add($seg)
  $sg = New-Object System.Windows.Media.PathGeometry
  $sg.Figures.Add($fig)
  $arc.Data = $sg
  $arc.RenderTransform = $spin
  $null = $g.Children.Add($track)
  $null = $g.Children.Add($arc)
  $g
}

function Format-Age([double]$ms) {
  if ($ms -lt 0) { return '' }
  $m = [int][Math]::Floor($ms / 60000)
  if ($m -lt 1) { return '<1m' }
  if ($m -lt 60) { return "${m}m" }
  $h = [int][Math]::Floor($m / 60)
  $rem = $m % 60
  if ($h -lt 24) { if ($rem -gt 0) { return "${h}h${rem}" } else { return "${h}h" } }
  return "$([int][Math]::Floor($h / 24))d"
}

function Send-Json($o) {
  $json = ConvertTo-Json $o -Compress -Depth 6
  [Console]::Out.WriteLine($json)
  [Console]::Out.Flush()
}

function Send-Clicked([string]$action, $extra = @{}) {
  $o = @{ type = 'clicked'; action = $action }
  foreach ($k in @($extra.Keys)) { $o[$k] = $extra[$k] }
  Send-Json $o
}

# ---- window -------------------------------------------------------------------------------------

$w = New-Object System.Windows.Window
$w.WindowStyle = 'None'
$w.AllowsTransparency = $true
$w.Background = BR $C.bg
$w.Topmost = $true
$w.ShowInTaskbar = $false
$w.ShowActivated = $false
$w.ResizeMode = 'NoResize'
$w.SizeToContent = 'WidthAndHeight'
$w.FontFamily = New-Object System.Windows.Media.FontFamily 'Microsoft YaHei UI, Segoe UI'
$w.Title = 'Island for Orca'

$root = New-Object System.Windows.Controls.StackPanel

$pillBox = New-Object System.Windows.Controls.Border
$panelBox = New-Object System.Windows.Controls.Border
$panelBox.Visibility = 'Collapsed'
$panelBox.Width = 440
$panelBox.HorizontalAlignment = 'Center'
$null = $root.Children.Add($pillBox)
$null = $root.Children.Add($panelBox)
$w.Content = $root

$w.add_SizeChanged({
  $w.Left = ([System.Windows.SystemParameters]::WorkArea.Width - $w.ActualWidth) / 2
  $w.Top = [System.Windows.SystemParameters]::WorkArea.Top
})
$w.add_KeyDown({
  if ($args[1].Key -eq 'Escape' -and $S.expanded) { $S.expanded = $false; $S.powerMenu = $false; Render-All }
})

# ---- shared click routing (Tag decides; ids never start with these prefixes) ---------------------

$script:onClick = {
  $tag = [string]$this.Tag
  if (-not $tag) { return }
  $e = $args[1]
  try { $e.Handled = $true } catch { }
  try {
    if ($tag -eq 'act:toggle') { $S.expanded = -not $S.expanded; $S.powerMenu = $false; Render-All }
    elseif ($tag -eq 'act:collapse') { $S.expanded = $false; $S.powerMenu = $false; Render-All }
    elseif ($tag -eq 'act:power') { $S.powerMenu = -not $S.powerMenu; Render-Panel }
    elseif ($tag -like 'pwr:*') { $S.powerMenu = $false; Send-Clicked 'power_off' @{ choice = $tag.Substring(4) } }
    elseif ($tag -like 'mode:*') { Send-Clicked 'set_mode' @{ mode = $tag.Substring(5) } }
    elseif ($tag -eq 'act:read') { Send-Clicked 'mark_all_read' }
    elseif ($tag -eq 'act:clear') { Send-Clicked 'clear_finished' }
    elseif ($tag -eq 'act:snooze') { Send-Clicked 'snooze' @{ minutes = 30 } }
    elseif ($tag -eq 'act:orca') {
      try { Start-Process 'orca://' } catch {
        $exe = Join-Path $env:LOCALAPPDATA 'Programs\orca\Orca.exe'
        if (Test-Path $exe) { Start-Process $exe } else { [Console]::Error.WriteLine('island: no orca:// scheme and no Orca.exe') }
      }
      # The protocol launch only hands the URL to the running Orca; it does not raise its window as macOS `open` does.
      try { $null = (New-Object -ComObject WScript.Shell).AppActivate('Orca') } catch { }
    }
    elseif ($tag -like 'dismiss:*') { Send-Clicked 'dismiss' @{ id = $tag.Substring(8) } }
    else { Send-Clicked 'jump' @{ id = $tag } }
  } catch { [Console]::Error.WriteLine("island click: $_") }
}

function Add-Click($el) {
  $el.Cursor = [System.Windows.Input.Cursors]::Hand
  $el.add_MouseLeftButtonUp($script:onClick)
}

# ---- pill ---------------------------------------------------------------------------------------

function Render-Pill {
  # Not `$s`: PowerShell variable names are case-insensitive, so a local $s would shadow the $S state table.
  $sum = $S.summary
  $blocked = if ($sum) { [int]$sum.blocked } else { 0 }
  $working = if ($sum) { [int]$sum.working } else { 0 }
  $unread  = if ($sum) { [int]$sum.unreadDone + [int]$sum.unreadFailed } else { 0 }
  $idle = ($blocked + $working + $unread) -eq 0

  if ($idle -and -not $S.config.idleVisible -and -not $S.expanded) { $w.Hide(); return }
  if (-not $w.IsVisible) { $w.Show() }

  $pillBox.Visibility = if ($S.expanded) { 'Collapsed' } else { 'Visible' }
  $panelBox.Visibility = if ($S.expanded) { 'Visible' } else { 'Collapsed' }

  $pill = New-Object System.Windows.Controls.Border
  $pill.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 16
  $pill.Padding = TH 14, 7, 14, 7
  $pill.Background = BR $C.panel
  $pill.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
  $pill.BorderBrush = if ($blocked -gt 0) { BR $C.orange } else { BR $C.stroke }
  $pill.Tag = 'act:toggle'
  Add-Click $pill

  $g = New-Object System.Windows.Controls.Grid
  $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = [System.Windows.GridLength]::Auto
  $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = New-Object System.Windows.GridLength -ArgumentList 1, 'Star'
  $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = [System.Windows.GridLength]::Auto
  $null = $g.ColumnDefinitions.Add($c0); $null = $g.ColumnDefinitions.Add($c1); $null = $g.ColumnDefinitions.Add($c2)
  $g.MinWidth = 150

  $left = New-Object System.Windows.Controls.StackPanel
  $left.Orientation = 'Horizontal'
  $idleLabel = ([string][char]0x2699)
  $waitLabel = ([string][char]0x7B49) + ([string][char]0x5F85) + " $blocked"
  if ($idle -and $S.config.idleVisible) {
    $null = $left.Children.Add((TXT $idleLabel 13 $C.dim))
  } elseif ($blocked -gt 0) {
    $null = $left.Children.Add((TXT ([string][char]0x26A0) 12 $C.amber))
    $wait = TXT $waitLabel 13 $C.amber $true
    $wait.Margin = TH 6, 0, 0, 0
    $null = $left.Children.Add($wait)
  } else {
    $null = $left.Children.Add((New-Spinner))
    $cnt = TXT "$working" 13 $C.text $true
    $cnt.Margin = TH 6, 0, 0, 0
    $null = $left.Children.Add($cnt)
  }
  [System.Windows.Controls.Grid]::SetColumn($left, 0)
  $null = $g.Children.Add($left)

  $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  $ageMsec = 0
  foreach ($it in $S.items.Values) {
    if ([string]$it.state -eq 'working' -and $it.startedAt) { $ageMsec = [Math]::Max($ageMsec, $now - [double]$it.startedAt) }
  }
  $right = TXT (Format-Age $ageMsec) 12 $C.dim
  $right.HorizontalAlignment = 'Right'
  [System.Windows.Controls.Grid]::SetColumn($right, 2)
  $null = $g.Children.Add($right)

  $pill.Child = $g
  $pillBox.Child = $pill
}

# ---- list panel ---------------------------------------------------------------------------------

function New-StatusGlyph([string]$state) {
  switch ($state) {
    'working' { return (New-Spinner) }
    'needs_you' { return (TXT '!' 12 $C.amber $true) }
    'done' { return (TXT ([string][char]0x2713) 12 $C.green $true) }
    'failed' { return (TXT ([string][char]0x2715) 12 $C.red $true) }
    default { return (TXT ([string][char]0x2013) 12 $C.dim) }
  }
}

function New-StatusText([string]$state) {
  $working = ([string][char]0x8FD0) + ([string][char]0x884C) + ([string][char]0x4E2D)
  $waiting = ([string][char]0x7B49) + ([string][char]0x5F85)
  $done    = ([string][char]0x5B8C) + ([string][char]0x6210)
  $failed  = ([string][char]0x5931) + ([string][char]0x8D25)
  $stop    = ([string][char]0x5DF2) + ([string][char]0x4E2D) + ([string][char]0x65AD)
  switch ($state) {
    'working'   { return @{ text = $working; color = $C.yellow } }
    'needs_you' { return @{ text = $waiting; color = $C.amber } }
    'done'      { return @{ text = $done;    color = $C.green } }
    'failed'    { return @{ text = $failed;  color = $C.red } }
    default     { return @{ text = $stop;    color = $C.dim } }
  }
}

function New-Row($it, [bool]$doneTab = $false, [double]$ageMs = 0) {
  $row = New-Object System.Windows.Controls.Border
  $row.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 10
  $row.Padding = TH 10, 7, 8, 7
  $row.Margin = TH 0, 0, 4, 6
  $row.Background = BR $C.card
  $row.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
  $row.BorderBrush = if ([string]$it.state -eq 'needs_you') { BR $C.amber } else { BR $C.stroke }
  $row.Tag = [string]$it.id
  Add-Click $row
  $row.add_MouseEnter({ $this.BorderBrush = BR $C.orange })
  $row.add_MouseLeave({
    $me = $this
    $mine = $S.items[[string]$me.Tag]
    $me.BorderBrush = if ($mine -and ([string]$mine.state -eq 'needs_you')) { BR $C.amber } else { BR $C.stroke }
  })

  $g = New-Object System.Windows.Controls.Grid
  $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = [System.Windows.GridLength]::Auto
  $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = New-Object System.Windows.GridLength -ArgumentList 1, 'Star'
  $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = [System.Windows.GridLength]::Auto
  $null = $g.ColumnDefinitions.Add($c0); $null = $g.ColumnDefinitions.Add($c1); $null = $g.ColumnDefinitions.Add($c2)

  $glyph = New-StatusGlyph ([string]$it.state)
  $glyph.VerticalAlignment = 'Top'
  $glyph.Margin = TH 0, 1, 8, 0
  [System.Windows.Controls.Grid]::SetColumn($glyph, 0)
  $null = $g.Children.Add($glyph)

  $mid = New-Object System.Windows.Controls.StackPanel
  $title = TXT ([string]$it.title) 13 $C.text
  $title.TextTrimming = 'CharacterEllipsis'
  $null = $mid.Children.Add($title)
  if (-not $doneTab -and $it.sub) {
    $sub = TXT ([string]$it.sub) 11 $C.dim
    $sub.TextTrimming = 'CharacterEllipsis'
    $sub.Margin = TH 0, 1, 0, 0
    $null = $mid.Children.Add($sub)
  }
  [System.Windows.Controls.Grid]::SetColumn($mid, 1)
  $null = $g.Children.Add($mid)

  $right = New-Object System.Windows.Controls.StackPanel
  $right.Orientation = 'Horizontal'
  $right.VerticalAlignment = 'Top'
  $st = New-StatusText ([string]$it.state)
  $null = $right.Children.Add((TXT $st.text 12 $st.color))
  $ageTxt = TXT (Format-Age $ageMs) 11 $C.dimmer
  $ageTxt.Margin = TH 8, 0, 0, 0
  $ageTxt.MinWidth = 30
  $null = $right.Children.Add($ageTxt)

  $arrow = TXT ([string][char]0x2197) 12 $C.dim
  $arrow.Margin = TH 8, 0, 0, 0
  $arrow.Tag = [string]$it.id
  Add-Click $arrow
  $null = $right.Children.Add($arrow)

  if (-not $doneTab) {
    $x = TXT ([string][char]0x00D7) 13 $C.dim $true
    $x.Margin = TH 8, 0, 0, 0
    $x.Tag = "dismiss:$($it.id)"
    Add-Click $x
    $null = $right.Children.Add($x)
  }
  [System.Windows.Controls.Grid]::SetColumn($right, 2)
  $null = $g.Children.Add($right)

  $row.Child = $g
  $row
}

function New-GroupHeader($grp) {
  $bar = New-Object System.Windows.Controls.StackPanel
  $bar.Orientation = 'Horizontal'
  $bar.Margin = TH 4, 4, 0, 4

  $icon = if ($grp.icon -and ([string]$grp.icon).Length -le 4) { [string]$grp.icon } else { [string][char]::ConvertFromUtf32(0x1F4C1) }
  $ic = TXT $icon 14 $C.text
  $ic.Margin = TH 0, 0, 6, 0
  $null = $bar.Children.Add($ic)

  $idx = [Math]::Abs(([string]$grp.name).GetHashCode()) % $groupColors.Count
  $null = $bar.Children.Add((TXT ([string]$grp.name) 13 $groupColors[$idx] $true))

  $cnt = $grp.counts
  $badge = $null; $color = $null
  if ([int]$cnt.needs_you -gt 0) { $badge = "$([int]$cnt.needs_you)"; $color = $C.orange }
  elseif ([int]$cnt.failed -gt 0) { $badge = "$([int]$cnt.failed)"; $color = $C.red }
  elseif ([int]$cnt.done -gt 0) { $badge = "$([int]$cnt.done)"; $color = $C.green }
  elseif ([int]$cnt.working -gt 0) { $badge = "$([int]$cnt.working)"; $color = $C.yellow }
  if ($badge) {
    $bd = New-Object System.Windows.Controls.Border
    $bd.CornerRadius = New-object System.Windows.CornerRadius -ArgumentList 8
    $bd.Background = BR $color
    $bd.Padding = TH 6, 1, 6, 1
    $bd.Margin = TH 8, 0, 0, 0
    $bd.Child = TXT $badge 11 '#111111' $true
    $null = $bar.Children.Add($bd)
  }
  $bar
}

function New-Body {
  $body = New-Object System.Windows.Controls.StackPanel
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  $doneEmpty = ([string][char]0x6700) + ([string][char]0x8FD1) + ([string][char]0x4E00) + ([string][char]0x5929) + ([string][char]0x6CA1) + ([string][char]0x6709) + ([string][char]0x7ED3) + ([string][char]0x675F) + ([string][char]0x7684) + ([string][char]0x4F1A) + ([string][char]0x8BDD)

  if ($S.mode -eq 'done') {
    if (@($S.history).Count -eq 0) {
      $empty = TXT $doneEmpty 12 $C.dim
      $empty.Margin = TH 8, 20, 8, 8
      $empty.HorizontalAlignment = 'Center'
      $null = $body.Children.Add($empty)
    }
    foreach ($h in @($S.history)) {
      if (-not $h.id) { continue }
      $ageMs = if ($h.finishedAt) { $now - [double]$h.finishedAt } else { 0 }
      $null = $body.Children.Add((New-Row $h $true $ageMs))
    }
    return $body
  }

  foreach ($grp in @($S.groups)) {
    if (-not $grp.name) { continue }
    $null = $body.Children.Add((New-GroupHeader $grp))
    foreach ($sec in @($grp.sections)) {
      if ($sec.name) {
        $head = TXT ([string]$sec.name) 11 $C.dim
        $head.Margin = TH 8, 2, 0, 3
        $null = $body.Children.Add($head)
      }
      foreach ($id in @($sec.ids)) {
        $it = $S.items[[string]$id]
        if (-not $it) { continue }
        $ageMs = 0
        if ([string]$it.state -eq 'working' -and $it.startedAt) { $ageMs = $now - [double]$it.startedAt }
        elseif ([string]$it.state -eq 'needs_you' -and $it.stateSince) { $ageMs = $now - [double]$it.stateSince }
        $null = $body.Children.Add((New-Row $it $false $ageMs))
      }
    }
  }
  if (@($body.Children).Count -eq 0) {
    $empty = TXT '...' 12 $C.dim
    $empty.Margin = TH 8, 20, 8, 8
    $empty.HorizontalAlignment = 'Center'
    $null = $body.Children.Add($empty)
  }
  $body
}

function New-PowerMenu {
  $box = New-Object System.Windows.Controls.Border
  $box.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 12
  $box.Background = BR '#18181B'
  $box.BorderBrush = BR $C.stroke
  $box.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
  $box.Padding = TH 4, 4, 4, 4
  $col = New-Object System.Windows.Controls.StackPanel
  $hourL   = ([string][char]0x5173) + ([string][char]0x95ED) + ' 1 ' + ([string][char]0x5C0F) + ([string][char]0x65F6)
  $morningL = ([string][char]0x5173) + ([string][char]0x5230) + ([string][char]0x660E) + ([string][char]0x65E9) + ' 8 ' + ([string][char]0x70B9)
  $foreverL = ([string][char]0x4E00) + ([string][char]0x76F4) + ([string][char]0x5173) + ([string][char]0x95ED)
  $cancelL  = ([string][char]0x53D6) + ([string][char]0x6D88)
  foreach ($mi in @(@('pwr:hour', $hourL), @('pwr:morning', $morningL), @('pwr:forever', $foreverL), @('pwr:cancel', $cancelL))) {
    $b = New-Object System.Windows.Controls.Border
    $b.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 8
    $b.Padding = TH 12, 6, 12, 6
    $b.Tag = $mi[0]
    Add-Click $b
    $b.add_MouseEnter({ $this.Background = BR $C.card })
    $b.add_MouseLeave({ $this.Background = [System.Windows.Media.Brushes]::Transparent })
    $b.Child = TXT $mi[1] 13 $C.text
    $null = $col.Children.Add($b)
  }
  $box.Child = $col
  $box
}

function Render-Panel {
  $panel = New-Object System.Windows.Controls.Border
  $panel.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 16
  $panel.Padding = TH 12, 10, 12, 10
  $panel.Background = BR $C.panel
  $panel.BorderBrush = BR $C.orange
  $panel.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1

  $col = New-Object System.Windows.Controls.StackPanel

  # header
  $head = New-Object System.Windows.Controls.Grid
  $h0 = New-Object System.Windows.Controls.ColumnDefinition; $h0.Width = New-Object System.Windows.GridLength -ArgumentList 1, 'Star'
  $h1 = New-Object System.Windows.Controls.ColumnDefinition; $h1.Width = [System.Windows.GridLength]::Auto
  $h2 = New-Object System.Windows.Controls.ColumnDefinition; $h2.Width = [System.Windows.GridLength]::Auto
  $null = $head.ColumnDefinitions.Add($h0); $null = $head.ColumnDefinitions.Add($h1); $null = $head.ColumnDefinitions.Add($h2)
  $title = TXT 'Island for Orca' 15 $C.text $true
  [System.Windows.Controls.Grid]::SetColumn($title, 0)
  $null = $head.Children.Add($title)
  $power = TXT ([string][char]0x23FB) 13 $C.dim
  $power.Tag = 'act:power'; $power.Margin = TH 8, 0, 0, 0; Add-Click $power
  [System.Windows.Controls.Grid]::SetColumn($power, 1)
  $null = $head.Children.Add($power)
  $collapseL = ([string][char]0x6536) + ([string][char]0x8D77)
  $collapse = TXT $collapseL 12 $C.dim
  $collapse.Tag = 'act:collapse'; $collapse.Margin = TH 12, 0, 0, 0; Add-Click $collapse
  [System.Windows.Controls.Grid]::SetColumn($collapse, 2)
  $null = $head.Children.Add($collapse)
  $null = $col.Children.Add($head)

  # tabs
  $tabs = New-Object System.Windows.Controls.StackPanel
  $tabs.Orientation = 'Horizontal'
  $tabs.Margin = TH 0, 8, 0, 6
  $tabProject = ([string][char]0x9879) + ([string][char]0x76EE)
  $tabDone = ([string][char]0x5B8C) + ([string][char]0x6210)
  foreach ($t in @(@('project', $tabProject), @('bot', 'Bot'), @('done', $tabDone))) {
    $tb = New-Object System.Windows.Controls.Border
    $tb.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 8
    $tb.Padding = TH 12, 4, 12, 4
    $tb.Margin = TH 0, 0, 6, 0
    $tb.Tag = "mode:$($t[0])"
    if ($S.mode -eq $t[0]) { $tb.Background = BR '#2E2E33' } else { Add-Click $tb }
    $tabColor = if ($S.mode -eq $t[0]) { $C.text } else { $C.dim }
    $tb.Child = TXT $t[1] 13 $tabColor
    $null = $tabs.Children.Add($tb)
  }
  $null = $col.Children.Add($tabs)

  # body
  $sv = New-Object System.Windows.Controls.ScrollViewer
  $sv.Content = New-Body
  $sv.MaxHeight = 400
  $sv.VerticalScrollBarVisibility = 'Auto'
  $null = $col.Children.Add($sv)

  # footer
  $foot = New-Object System.Windows.Controls.StackPanel
  $foot.Orientation = 'Horizontal'
  $foot.Margin = TH 0, 8, 0, 0
  $finished = if ($S.summary) { [int]$S.summary.finished } else { 0 }
  $readL = ([string][char]0x5168) + ([string][char]0x90E8) + ([string][char]0x5DF2) + ([string][char]0x8BFB)
  $clearL = ([string][char]0x6E05) + ([string][char]0x7A7A) + ([string][char]0x5B8C) + ([string][char]0x6210) + " ($finished)"
  $snoozeL = ([string][char]0x6682) + ([string][char]0x505C) + ' 30 ' + ([string][char]0x5206) + ([string][char]0x949F)
  $orcaL = ([string][char]0x6253) + ([string][char]0x5F00) + ' Orca'
  foreach ($f in @(@('act:read', $readL), @('act:clear', $clearL), @('act:snooze', $snoozeL), @('act:orca', $orcaL))) {
    $fb = New-Object System.Windows.Controls.Border
    $fb.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 8
    $fb.Padding = TH 8, 4, 8, 4
    $fb.Tag = $f[0]
    Add-Click $fb
    $fb.add_MouseEnter({ $this.Background = BR $C.cardHover })
    $fb.add_MouseLeave({ $this.Background = [System.Windows.Media.Brushes]::Transparent })
    $fb.Child = TXT $f[1] 12 $C.dim
    $null = $foot.Children.Add($fb)
  }
  $null = $col.Children.Add($foot)

  if ($S.powerMenu) {
    $overlay = New-Object System.Windows.Controls.Grid
    $menuHost = New-Object System.Windows.Controls.StackPanel
    $menuHost.HorizontalAlignment = 'Right'
    $menuHost.Margin = TH 0, 4, 4, 0
    $null = $menuHost.Children.Add((New-PowerMenu))
    $null = $overlay.Children.Add($col)
    $null = $overlay.Children.Add($menuHost)
    $panel.Child = $overlay
  } else {
    $panel.Child = $col
  }
  $panelBox.Child = $panel
}

function Render-All {
  try {
    Render-Pill
    if ($S.expanded) { Render-Panel }
  } catch { [Console]::Error.WriteLine("island render: $_") }
}

# ---- protocol -----------------------------------------------------------------------------------

$handler = {
  param([string]$line)
  try {
    $msg = $line.TrimStart([char]0xFEFF).Trim() | ConvertFrom-Json  # FEFF: redirected-stdin BOM survives Trim
    switch ([string]$msg.type) {
      'hello' { $S.config = $msg.config; Send-Json @{ type = 'ready'; v = 1; impl = 'wpf' } }
      'config' { $S.config = $msg.config; Render-All }
      'summary' { $S.summary = $msg; Render-All }
      'upsert' { $S.items[[string]$msg.item.id] = $msg.item; Render-All }
      'remove' { $S.items.Remove([string]$msg.id); Render-All }
      'groups' { $S.groups = @($msg.groups); $S.mode = [string]$msg.mode; if ($S.expanded) { Render-Panel } }
      'history' { $S.history = @($msg.rows); if ($S.expanded) { Render-Panel } }
      'ping' { Send-Json @{ type = 'pong'; seq = $msg.seq } }
      'reset' { $S.items.Clear(); $S.groups = @(); $S.history = @(); $S.summary = $null; Render-All }
      default { }
    }
  } catch { [Console]::Error.WriteLine("island msg: $_") }
}

$ctx = @{ disp = $w.Dispatcher; handler = $handler; win = $w }
$pump = {
  param($ctx)
  try {
    while ($true) {
      $line = [Console]::In.ReadLine()
      if ($null -eq $line) { break }
      $ctx.disp.Invoke([Action]{ & $ctx.handler $line })
    }
  } catch { [Console]::Error.WriteLine("island pump: $_") }
  try { $ctx.disp.Invoke([Action]{ $ctx.win.Close() }) } catch { }
}

# start the shared spinner animation
$anim = New-Object System.Windows.Media.Animation.DoubleAnimation -ArgumentList 0, 360, (New-Object System.Windows.Duration (New-Object System.TimeSpan 0, 0, 0, 0, 1200))
$anim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
$null = $spin.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $anim)

# 1 s tick refreshes pill ages/times; panel (expanded) re-renders only on messages, so scroll position survives
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [System.TimeSpan]::FromSeconds(1)
$timer.add_Tick({ try { Render-Pill } catch { [Console]::Error.WriteLine("island tick: $_") } })
$timer.Start()

$w.add_Closed({ $w.Dispatcher.InvokeShutdown() })
$w.Show()
# Non-activating, like the macOS panel: a click on the island must not take keyboard focus from the terminal.
# WS_EX_NOACTIVATE (instead of a WM_MOUSEACTIVATE hook: PowerShell passes the hook's ref bool by value, so it cannot mark it handled).
Add-Type -Namespace Island -Name Win32 -MemberDefinition '[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i); [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);'
$hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($w)).Handle
[void][Island.Win32]::SetWindowLong($hwnd, -20, [Island.Win32]::GetWindowLong($hwnd, -20) -bor 0x08000000)
Render-All

$psh = [powershell]::Create()
$rs = [runspacefactory]::CreateRunspace()
$rs.Open()
$psh.Runspace = $rs
$null = $psh.AddScript($pump).AddArgument($ctx)
$null = $psh.BeginInvoke()

# pumps the dispatcher until the window closes (stdin EOF -> pump closes it)
[System.Windows.Threading.Dispatcher]::Run()

$timer.Stop()
try { $psh.Stop() } catch { }
try { $rs.Close() } catch { }
exit 0
} catch {
  [Console]::Error.WriteLine("island fatal: $_")
  exit 1
}