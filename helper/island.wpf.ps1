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
try {
  # Non-activating window (WS_EX_NOACTIVATE), toggled off only while a rename box needs the keyboard; focus restoration.
  Add-Type -Namespace Island -Name Win32 -MemberDefinition '[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i); [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v); [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int hh, uint f); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);'
} catch { [Console]::Error.WriteLine("island: Win32 Add-Type failed: $_"); exit 1 }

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
  view      = 'list'    # list | settings (the ⚙ panel)
  dropdown  = $null     # settings key whose choices are open
  editing   = $null     # row id being renamed
  draft     = ''
  editBox   = $null
  prevFg    = [IntPtr]::Zero
  pillKey   = ''        # what the pill currently shows; re-render only when it changes
  ctrl      = @{}       # settings key -> its live control (updated in place)
  renameRows = @{}      # session id -> its row in the settings panel's rename list
  toast     = ''        # the worker's last toast text; replaces the footer while it shows
  toastUndo = $false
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

# Bring Orca to the front, as the macOS helper's activateOrca() does before a jump and for 打开 Orca.
# The worker's terminal.focus / workspace.open and the orca:// protocol hand-off only act inside Orca; nothing raises its window.
function Activate-Orca {
  try { $null = (New-Object -ComObject WScript.Shell).AppActivate('Orca') } catch { }
}

# A setting: the worker answers with a fresh `config`; show the new value at once so a second click steps from it.
# The control is updated in place: rebuilding the panel here would leave WPF's hit-tested element detached,
# and a next click without a mouse move (step + twice) would be dropped.
function Send-Setting([string]$key, $value) {
  $S.config.$key = $value
  Update-Control $key
  Send-Json @{ type = 'clicked'; action = 'setting'; key = $key; value = $value }
}

function Update-Control([string]$key) {
  $ctl = $S.ctrl[$key]
  if (-not $ctl) { return }
  switch ($ctl.kind) {
    'toggle' {
      $on = [bool]$S.config.$key
      $ctl.box.Background = BR $(if ($on) { $C.orange } else { $C.track })
      $ctl.knob.HorizontalAlignment = if ($on) { 'Right' } else { 'Left' }
    }
    'step' {
      $v = [int]$S.config.$key
      $ctl.num.Text = "$v $(([string][char]0x79D2))"
      $ctl.minus.Foreground = BR $(if ($v -gt 5) { $C.text } else { $C.dimmer }); $ctl.minus.Tag = $(if ($v -gt 5) { "step:${key}:-5" } else { $null })
      $ctl.plus.Foreground = BR $(if ($v -lt 3600) { $C.text } else { $C.dimmer }); $ctl.plus.Tag = $(if ($v -lt 3600) { "step:${key}:5" } else { $null })
    }
    'choice' {
      $cur = [string]$S.config.$key
      $sel = $ctl.options | Where-Object { $_[0] -eq $cur } | Select-Object -First 1
      $ctl.label.Text = $(if ($sel) { [string]$sel[1] } else { $cur })
      if ($ctl.list -and $S.dropdown -ne $key) { $null = $ctl.col.Children.Remove($ctl.list); $ctl.list = $null }
      if (-not $ctl.list) { $ctl.chev.Text = [string][char]0x2304 }
    }
  }
}

# The choice's own small list of options (the macOS ChoiceRow); shown under the capsule, pushing the rows below down.
function New-ChoiceOptions([string]$key, [object[]]$options) {
  $cur = [string]$S.config.$key
  $list = New-Object System.Windows.Controls.Border
  $list.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 6
  $list.Background = BR $C.cardHover
  $list.BorderBrush = BR $C.stroke; $list.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
  $list.Margin = TH 0, 3, 0, 0
  $list.Padding = TH 0, 3, 0, 3
  $lc = New-Object System.Windows.Controls.StackPanel
  foreach ($o in $options) {
    $r = New-Object System.Windows.Controls.DockPanel
    $r.Height = 24; $r.Tag = "pick:$key=$($o[0])"; Add-Click $r
    $r.Background = [System.Windows.Media.Brushes]::Transparent
    if ($o[0] -eq $cur) {
      $chk = TXT ([string][char]0x2713) 9 $C.text $true
      [System.Windows.Controls.DockPanel]::SetDock($chk, 'Right'); $chk.Margin = TH 8, 0, 0, 0
      $null = $r.Children.Add($chk)
    }
    $t = TXT ([string]$o[1]) 11.5 $(if ($o[0] -eq $cur) { $C.text } else { $C.dim }) ([bool]($o[0] -eq $cur))
    $t.Margin = TH 9, 0, 9, 0; $t.VerticalAlignment = 'Center'
    $null = $r.Children.Add($t)
    $null = $lc.Children.Add($r)
  }
  $list.Child = $lc
  $list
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
    if ($tag -eq 'act:toggle') { $S.expanded = -not $S.expanded; $S.powerMenu = $false; $S.view = 'list'; $S.dropdown = $null; Render-All }
    elseif ($tag -eq 'act:collapse') { $S.expanded = $false; $S.powerMenu = $false; $S.view = 'list'; $S.dropdown = $null; Render-All }
    elseif ($tag -eq 'act:power') { $S.powerMenu = -not $S.powerMenu; Render-Panel }
    elseif ($tag -eq 'act:settings') { $S.view = 'settings'; $S.powerMenu = $false; $S.dropdown = $null; $S.expanded = $true; $S.ctrl = @{}; Render-Pill; Render-Panel }
    elseif ($tag -eq 'act:back') { $S.view = 'list'; $S.dropdown = $null; Render-Panel }
    elseif ($tag -like 'toggle:*') { $k = $tag.Substring(7); Send-Setting $k (-not [bool]$S.config.$k) }
    elseif ($tag -like 'choice:*') { $k = $tag.Substring(7); $ctl = $S.ctrl[$k]; if ($ctl -and $ctl.list) { $S.dropdown = $null; Update-Control $k } else { $S.dropdown = $k; Open-Choice $k } }
    elseif ($tag -like 'pick:*') { $p = $tag.Substring(5).Split('='); $S.dropdown = $null; Send-Setting $p[0] $p[1] }
    elseif ($tag -like 'step:*') { $p = $tag.Substring(5); $i = $p.LastIndexOf(':'); $k = $p.Substring(0, $i); Send-Setting $k ([int]$S.config.$k + [int]$p.Substring($i + 1)) }
    elseif ($tag -like 'rename:*') { if ($S.editing -ne $tag.Substring(7)) { Begin-Rename $tag.Substring(7) } }
    elseif ($tag -like 'pwr:*') { $S.powerMenu = $false; Send-Clicked 'power_off' @{ choice = $tag.Substring(4) } }
    elseif ($tag -like 'mode:*') { Send-Clicked 'set_mode' @{ mode = $tag.Substring(5) } }
    elseif ($tag -eq 'act:read') { Send-Clicked 'mark_all_read' }
    elseif ($tag -eq 'act:undo') { $S.toast = ''; Render-Panel; Send-Clicked 'undo' }
    elseif ($tag -eq 'act:clear') { Send-Clicked 'clear_finished' }
    elseif ($tag -eq 'act:snooze') { Send-Clicked 'snooze' @{ minutes = 30 } }
    elseif ($tag -eq 'act:orca') {
      try { Start-Process 'orca://' } catch {
        $exe = Join-Path $env:LOCALAPPDATA 'Programs\orca\Orca.exe'
        if (Test-Path $exe) { Start-Process $exe } else { [Console]::Error.WriteLine('island: no orca:// scheme and no Orca.exe') }
      }
      Activate-Orca
    }
    elseif ($tag -like 'dismiss:*') { Send-Clicked 'dismiss' @{ id = $tag.Substring(8) } }
    else { Activate-Orca; Send-Clicked 'jump' @{ id = $tag }; $S.expanded = $false; $S.powerMenu = $false; $S.view = 'list'; Render-All }
  } catch { [Console]::Error.WriteLine("island click: $_") }
}

function Add-Click($el) {
  $el.Cursor = [System.Windows.Input.Cursors]::Hand
  # A TextBlock is only hit-testable on its glyphs: give the whole frame a click target.
  if ($el -is [System.Windows.Controls.TextBlock] -and -not $el.Background) { $el.Background = [System.Windows.Media.Brushes]::Transparent }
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

  if ($idle -and -not $S.config.idleVisible -and -not $S.expanded) { $S.pillKey = 'hidden'; $w.Hide(); return }
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  $ageMsec = 0
  foreach ($it in $S.items.Values) {
    # 等待: the oldest wait, as its row and the macOS pill show it (not an unrelated running task); otherwise the longest-running task.
    $from = if ($blocked -gt 0) { if ([string]$it.state -eq 'needs_you') { $it.stateSince } } elseif ([string]$it.state -eq 'working') { $it.startedAt }
    if ($from) { $ageMsec = [Math]::Max($ageMsec, $now - [double]$from) }
  }
  $ageText = Format-Age $ageMsec
  # Rebuild only when something shown changed: the 1 s tick used to replace the pill under a hovering mouse,
  # and WPF then dropped the next click (the element it had hit-tested was gone).
  $key = "$blocked|$working|$unread|$idle|$([bool]$S.config.idleVisible)|$($S.expanded)|$ageText"
  if ($key -eq $S.pillKey -and $w.IsVisible) { return }
  $S.pillKey = $key
  if (-not $w.IsVisible) { $w.Show() }

  $pillBox.Visibility = if ($S.expanded) { 'Collapsed' } else { 'Visible' }
  $panelBox.Visibility = if ($S.expanded) { 'Visible' } else { 'Collapsed' }

  $pill = New-Object System.Windows.Controls.Border
  $pill.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 16
  $pill.Padding = TH 14, 7, 14, 7
  $pill.Background = BR $C.panel
  $pill.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
  $pill.BorderBrush = if ($blocked -gt 0) { BR $C.orange } else { BR $C.stroke }
  # The idle pill is only a gear: it opens the settings (as on macOS when nothing is left to list).
  $pill.Tag = if ($idle) { 'act:settings' } else { 'act:toggle' }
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

  $right = TXT $ageText 12 $C.dim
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

function New-Section([string]$name) {
  $t = TXT $name 11 $C.dim $true
  $t.Margin = TH 0, 6, 0, 8
  $t
}

function New-RowLabel([string]$title, [string]$text) {
  $col = New-Object System.Windows.Controls.StackPanel
  $null = $col.Children.Add((TXT $title 12.5 $C.text $true))
  if ($text) {
    $d = TXT $text 11 $C.dim
    $d.TextWrapping = 'Wrap'; $d.MaxWidth = 240; $d.Margin = TH 0, 2, 0, 0
    $null = $col.Children.Add($d)
  }
  $col
}

function New-SettingRow($label, $control) {
  $g = New-Object System.Windows.Controls.Grid
  $c0 = New-Object System.Windows.Controls.ColumnDefinition; $c0.Width = [System.Windows.GridLength]::Auto
  $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = [System.Windows.GridLength]::Auto
  $null = $g.ColumnDefinitions.Add($c0); $null = $g.ColumnDefinitions.Add($c1)
  $label.Margin = TH 0, 0, 12, 0
  [System.Windows.Controls.Grid]::SetColumn($label, 0); $null = $g.Children.Add($label)
  $control.VerticalAlignment = 'Top'
  [System.Windows.Controls.Grid]::SetColumn($control, 1); $null = $g.Children.Add($control)
  $g.Margin = TH 0, 0, 0, 10
  $g
}

function New-Toggle([string]$key) {
  $on = [bool]$S.config.$key
  $box = New-Object System.Windows.Controls.Border
  $box.Width = 40; $box.Height = 22
  $box.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 11
  $box.Background = BR $(if ($on) { $C.orange } else { $C.track })
  $knob = New-Object System.Windows.Shapes.Ellipse
  $knob.Width = 16; $knob.Height = 16; $knob.Fill = [System.Windows.Media.Brushes]::White
  $knob.HorizontalAlignment = if ($on) { 'Right' } else { 'Left' }
  $knob.VerticalAlignment = 'Center'; $knob.Margin = TH 3, 0, 3, 0
  $box.Child = $knob
  $box.Tag = "toggle:$key"; Add-Click $box
  $box.HorizontalAlignment = 'Right'
  $S.ctrl[$key] = @{ kind = 'toggle'; box = $box; knob = $knob }
  $box
}

function Open-Choice([string]$key) {
  $ctl = $S.ctrl[$key]
  if (-not $ctl -or $ctl.list) { return }
  $ctl.list = New-ChoiceOptions $key $ctl.options
  $null = $ctl.col.Children.Add($ctl.list)
  $ctl.chev.Text = [string][char]0x2303
}

# A capsule that opens its own small list of options (the macOS ChoiceRow); choices push the rows below down.
function New-Choice([string]$key, [object[]]$options) {
  $col = New-Object System.Windows.Controls.StackPanel
  $cur = [string]$S.config.$key
  $sel = $options | Where-Object { $_[0] -eq $cur } | Select-Object -First 1
  $box = New-Object System.Windows.Controls.Border
  $box.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 6
  $box.Background = BR $C.card
  $box.Padding = TH 9, 4, 9, 4
  $box.MinWidth = 96
  $box.Height = 24
  $row = New-Object System.Windows.Controls.DockPanel
  $chev = TXT ([string][char]0x2304) 9 $C.dim
  $chev.Margin = TH 6, 1, 0, 0
  [System.Windows.Controls.DockPanel]::SetDock($chev, 'Right')
  $null = $row.Children.Add($chev)
  $txt = TXT $(if ($sel) { [string]$sel[1] } else { $cur }) 11.5 $C.text
  $txt.HorizontalAlignment = 'Center'
  $null = $row.Children.Add($txt)
  $box.Child = $row
  $box.Tag = "choice:$key"; Add-Click $box
  $null = $col.Children.Add($box)
  $S.ctrl[$key] = @{ kind = 'choice'; col = $col; label = $txt; chev = $chev; options = $options; list = $null }
  if ($S.dropdown -eq $key) { Open-Choice $key }
  $col.HorizontalAlignment = 'Right'
  $col
}

# A number in seconds, changed 5 at a time (5..3600, the worker's range).
function New-Step([string]$key) {
  $v = [int]$S.config.$key
  $box = New-Object System.Windows.Controls.Border
  $box.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 6
  $box.Background = BR $C.card
  $box.Height = 24
  $row = New-Object System.Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'
  $minus = $null; $plus = $null; $num = $null
  foreach ($b in @(@('-', -5, ($v -gt 5)), @('+', 5, ($v -lt 3600)))) {
    $t = TXT ([string]$b[0]) 11 $(if ($b[2]) { $C.text } else { $C.dimmer }) $true
    $t.Width = 24; $t.TextAlignment = 'Center'; $t.VerticalAlignment = 'Center'
    if ($b[2]) { $t.Tag = "step:${key}:$($b[1])" }
    Add-Click $t
    if ($b[0] -eq '-') { $minus = $t } else { $plus = $t }
    $null = $row.Children.Add($t)
    if ($b[0] -eq '-') {
      $num = TXT "$v $(([string][char]0x79D2))" 11.5 $C.text
      $num.Width = 48; $num.TextAlignment = 'Center'; $num.VerticalAlignment = 'Center'
      $null = $row.Children.Add($num)
    }
  }
  $box.Child = $row
  $box.HorizontalAlignment = 'Right'
  $S.ctrl[$key] = @{ kind = 'step'; num = $num; minus = $minus; plus = $plus }
  $box
}

# Session renaming needs the keyboard: the window is non-activating, so lift that for the edit box only.
function Set-NoActivate([bool]$on) {
  $ex = [Island.Win32]::GetWindowLong($script:hwnd, -20)
  $ex = if ($on) { $ex -bor 0x08000000 } else { $ex -band (-bnot 0x08000000) }
  [void][Island.Win32]::SetWindowLong($script:hwnd, -20, $ex)
  [void][Island.Win32]::SetWindowPos($script:hwnd, [IntPtr]::Zero, 0, 0, 0, 0, 0x0027) # NOMOVE|NOSIZE|NOZORDER|FRAMECHANGED
}

function New-RenameRow($it) {
  # One session row; its child is swapped in place between title and edit box (no panel rebuild, so the scroll stays put).
  $id = [string]$it.id
  $r = New-Object System.Windows.Controls.Border
  $r.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 6
  $r.Height = 32; $r.Margin = TH 0, 0, 0, 4
  $r.Padding = TH 8, 0, 8, 0
  $r.Tag = "rename:$id"; Add-Click $r
  $S.renameRows[$id] = $r
  Set-RenameRow $id
  $r
}

function Set-RenameRow([string]$id) {
  $r = $S.renameRows[$id]
  if (-not $r) { return }
  $it = $S.items[$id]
  $editing = ($S.editing -eq $id)
  $r.Background = BR $(if ($editing) { '#303036' } else { '#222227' })
  $g = New-Object System.Windows.Controls.DockPanel
  if ($editing) {
    $tb = New-Object System.Windows.Controls.TextBox
    $tb.Text = $S.draft; $tb.FontSize = 12.5; $tb.Foreground = BR $C.text; $tb.Background = [System.Windows.Media.Brushes]::Transparent
    $tb.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 0; $tb.VerticalContentAlignment = 'Center'
    $tb.add_KeyDown({
      $e = $args[1]
      if ($e.Key -eq 'Return') { $S.draft = [string]$this.Text; $e.Handled = $true; End-Rename $true }
      elseif ($e.Key -eq 'Escape') { $e.Handled = $true; End-Rename $false }
    })
    $tb.add_LostFocus({ if ($S.editing -and $S.editBox -eq $this) { $S.draft = [string]$this.Text; End-Rename $false } })
    $S.editBox = $tb
    $null = $g.Children.Add($tb)
  } else {
    $mid = New-Object System.Windows.Controls.StackPanel
    $null = $mid.Children.Add((TXT ([string]$it.title) 12.5 $C.text))
    $meta = (@($it.agent, $it.project) | Where-Object { $_ }) -join ' · '
    if ($meta) { $m = TXT $meta 11 $C.dim; $m.Margin = TH 0, 1, 0, 0; $null = $mid.Children.Add($m) }
    $null = $g.Children.Add($mid)
    $hint = TXT '点一下改名' 11 $C.dimmer
    [System.Windows.Controls.DockPanel]::SetDock($hint, 'Right'); $hint.VerticalAlignment = 'Center'
    $null = $g.Children.Add($hint)
  }
  $g.VerticalAlignment = 'Center'
  $r.Child = $g
}

function Begin-Rename([string]$id) {
  if ($S.editing) { End-Rename $false }
  $S.editing = $id
  $S.draft = [string]$S.items[$id].name
  if (-not $S.draft) { $S.draft = [string]$S.items[$id].title }
  $S.prevFg = [Island.Win32]::GetForegroundWindow()
  Set-NoActivate $false
  try { [void][Island.Win32]::SetForegroundWindow($script:hwnd); [void]$w.Activate() } catch { }
  Set-RenameRow $id
  # Activate() only brings the window forward: the Win32 keyboard focus must follow, or WPF's Focus() only sets logical focus.
  $w.Dispatcher.BeginInvoke([Action]{
    try { [void][Island.Win32]::SetFocus($script:hwnd) } catch { }
    if ($S.editBox) { $null = $S.editBox.Focus(); $S.editBox.SelectAll() }
  })
}

function End-Rename([bool]$save) {
  $id = $S.editing
  if ($save -and $id) { Send-Clicked 'rename' @{ id = $id; name = $S.draft } }
  $S.editing = $null; $S.editBox = $null
  Set-NoActivate $true
  if ($S.prevFg -ne [IntPtr]::Zero) { [void][Island.Win32]::SetForegroundWindow($S.prevFg) }
  if ($id) { Set-RenameRow $id }
}

function New-RenameList {
  $S.renameRows = @{}
  $col = New-Object System.Windows.Controls.StackPanel
  $null = $col.Children.Add((TXT '重命名会话' 12.5 $C.text $true))
  $rows = @($S.items.Values | Where-Object { -not $_.kind -or $_.kind -eq 'session' })
  if ($rows.Count -eq 0) {
    $e = TXT '当前没有会话' 11 $C.dim; $e.Margin = TH 0, 4, 0, 0
    $null = $col.Children.Add($e)
  } else {
    $box = New-Object System.Windows.Controls.ScrollViewer
    $box.MaxHeight = 145; $box.Margin = TH 0, 4, 0, 0
    $box.VerticalScrollBarVisibility = 'Auto'
    $list = New-Object System.Windows.Controls.StackPanel
    foreach ($it in $rows) { $null = $list.Children.Add((New-RenameRow $it)) }
    $box.Content = $list
    $null = $col.Children.Add($box)
  }
  $col
}

# The ⚙ panel, section by section as on macOS; only the settings that take effect on Windows are listed.
function New-Settings {
  $col = New-Object System.Windows.Controls.StackPanel
  $head = New-Object System.Windows.Controls.StackPanel; $head.Orientation = 'Horizontal'; $head.Margin = TH 0, 2, 0, 6
  $back = TXT ([string][char]0x2039) 18 $C.text $true
  $back.Width = 24; $back.TextAlignment = 'Center'; $back.Margin = TH 0, -3, 4, 0
  $back.Tag = 'act:back'; Add-Click $back
  $null = $head.Children.Add($back)
  $null = $head.Children.Add((TXT '设置' 13 $C.text $true))
  $null = $col.Children.Add($head)

  $null = $col.Children.Add((New-Section '提醒'))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '提醒强度' '安静只提醒需要你处理的和失败的；标准；全部') (New-Choice 'preset' @(@('quiet', '安静'), @('standard', '标准'), @('all', '全部')))))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '声音' '状态变化时播放系统提示音') (New-Toggle 'sounds')))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '系统通知兜底' 'Island 程序不可用时改用系统通知') (New-Toggle 'systemNotifications')))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '完成提醒的最短时长' '比这更短的任务完成时不提醒') (New-Step 'minWorkSec')))

  $null = $col.Children.Add((New-Section '显示'))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '空闲时也显示小岛' '没有任务时保留一个只带齿轮的小胶囊；关闭时完全隐藏') (New-Toggle 'idleVisible')))

  $null = $col.Children.Add((New-Section '数据'))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '显示 Orca 的待你决定' '读取 bot 的问题、插件授权、失败的自动化和编排关卡') (New-Toggle 'orcaSource')))
  $null = $col.Children.Add((New-SettingRow (New-RowLabel '记录事件' '把每个 agent 和工作区事件写入插件存储，用于排查问题') (New-Toggle 'record')))
  $null = $col.Children.Add((New-RenameList))

  $note = TXT '总开关是右上角的 ⏻；「Island 程序」等其余设置在 Orca 设置 → 插件 → Island for Orca → 详情' 10.5 $C.dimmer
  $note.TextWrapping = 'Wrap'; $note.Margin = TH 0, 6, 0, 12
  $null = $col.Children.Add($note)
  $col
}

function Render-Panel {
  $panel = New-Object System.Windows.Controls.Border
  $panel.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 16
  $panel.Padding = TH 12, 10, 12, 10
  $panel.Background = BR $C.panel
  $panel.BorderBrush = BR $C.orange
  $panel.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1

  $col = New-Object System.Windows.Controls.StackPanel

  # header: title, then the two icon buttons (⚙ settings, ⏻ power) and 收起
  $head = New-Object System.Windows.Controls.Grid
  $h0 = New-Object System.Windows.Controls.ColumnDefinition; $h0.Width = New-Object System.Windows.GridLength -ArgumentList 1, 'Star'
  $h1 = New-Object System.Windows.Controls.ColumnDefinition; $h1.Width = [System.Windows.GridLength]::Auto
  $h2 = New-Object System.Windows.Controls.ColumnDefinition; $h2.Width = [System.Windows.GridLength]::Auto
  $null = $head.ColumnDefinitions.Add($h0); $null = $head.ColumnDefinitions.Add($h1); $null = $head.ColumnDefinitions.Add($h2)
  $title = TXT 'Island for Orca' 15 $C.text $true
  [System.Windows.Controls.Grid]::SetColumn($title, 0)
  $null = $head.Children.Add($title)
  $icons = New-Object System.Windows.Controls.StackPanel
  $icons.Orientation = 'Horizontal'
  $gear = TXT ([string][char]0x2699) 13 $C.dim
  $gear.Tag = 'act:settings'; $gear.Margin = TH 8, 0, 0, 0; Add-Click $gear
  $null = $icons.Children.Add($gear)
  $power = TXT ([string][char]0x23FB) 13 $C.dim
  $power.Tag = 'act:power'; $power.Margin = TH 10, 0, 0, 0; Add-Click $power
  $null = $icons.Children.Add($power)
  [System.Windows.Controls.Grid]::SetColumn($icons, 1)
  $null = $head.Children.Add($icons)
  $collapseL = ([string][char]0x6536) + ([string][char]0x8D77)
  $collapse = TXT $collapseL 12 $C.dim
  $collapse.Tag = 'act:collapse'; $collapse.Margin = TH 12, 0, 0, 0; Add-Click $collapse
  [System.Windows.Controls.Grid]::SetColumn($collapse, 2)
  $null = $head.Children.Add($collapse)
  $null = $col.Children.Add($head)

  if ($S.view -eq 'settings') {
    $sv = New-Object System.Windows.Controls.ScrollViewer
    $sv.Content = New-Settings
    $sv.MaxHeight = 460
    $sv.VerticalScrollBarVisibility = 'Auto'
    $null = $col.Children.Add($sv)
    $panel.Child = $col
    $panelBox.Child = $panel
    return
  }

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

  # footer; while a toast shows it takes the footer's place (as on macOS), with 撤销 when the worker offers it
  $foot = New-Object System.Windows.Controls.StackPanel
  $foot.Orientation = 'Horizontal'
  $foot.Margin = TH 0, 8, 0, 0
  $foot.MinHeight = 28
  if ($S.toast) {
    $null = $foot.Children.Add((TXT $S.toast 11 $C.text))
    if ($S.toastUndo) {
      $undo = New-Object System.Windows.Controls.Border
      $undo.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 6
      $undo.Padding = TH 10, 0, 10, 0; $undo.Height = 24; $undo.Margin = TH 12, 0, 0, 0
      $undo.Background = BR '#26262B'
      $undo.Tag = 'act:undo'; Add-Click $undo
      $undo.Child = TXT '撤销' 11 $C.orange $true
      $null = $foot.Children.Add($undo)
    }
  } else {
    $finished = if ($S.summary) { [int]$S.summary.finished } else { 0 }
    $readL = ([string][char]0x5168) + ([string][char]0x90E8) + ([string][char]0x5DF2) + ([string][char]0x8BFB)
    $clearL = ([string][char]0x6E05) + ([string][char]0x7A7A) + ([string][char]0x5B8C) + ([string][char]0x6210) + " ($finished)"
    $snoozeL = ([string][char]0x6682) + ([string][char]0x505C) + ' 30 ' + ([string][char]0x5206) + ([string][char]0x949F)
    $orcaL = ([string][char]0x6253) + ([string][char]0x5F00) + ' Orca'
    foreach ($f in @(@('act:read', $readL), @('act:clear', $clearL), @('act:snooze', $snoozeL), @('act:orca', $orcaL))) {
      # 清除完成 is offered only when there is something to clear (macOS dims it otherwise)
      $off = ($f[0] -eq 'act:clear' -and $finished -eq 0)
      $fb = New-Object System.Windows.Controls.Border
      $fb.CornerRadius = New-Object System.Windows.CornerRadius -ArgumentList 8
      $fb.Padding = TH 8, 4, 8, 4
      $fb.Tag = $f[0]
      if (-not $off) { Add-Click $fb }
      $fb.add_MouseEnter({ $this.Background = BR $C.cardHover })
      $fb.add_MouseLeave({ $this.Background = [System.Windows.Media.Brushes]::Transparent })
      $fb.Child = TXT $f[1] 12 $(if ($off) { $C.dimmer } else { $C.dim })
      $null = $foot.Children.Add($fb)
    }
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
    # The settings panel is rebuilt only on demand: a rebuild under a resting mouse makes WPF drop the next click.
    if ($S.expanded -and $S.view -eq 'list') { Render-Panel }
  } catch { [Console]::Error.WriteLine("island render: $_") }
}

# ---- protocol -----------------------------------------------------------------------------------

$handler = {
  param([string]$line)
  try {
    $msg = $line.TrimStart([char]0xFEFF).Trim() | ConvertFrom-Json  # FEFF: redirected-stdin BOM survives Trim
    switch ([string]$msg.type) {
      'hello' { $S.config = $msg.config; Send-Json @{ type = 'ready'; v = 1; impl = 'wpf' } }
      'config' {
        $S.config = $msg.config
        if ($S.expanded -and $S.view -eq 'settings') { foreach ($k in @($S.ctrl.Keys)) { Update-Control $k }; Render-Pill } else { Render-All }
      }
      'summary' { $S.summary = $msg; Render-All }
      'upsert' { $S.items[[string]$msg.item.id] = $msg.item; Render-All; if ($S.view -eq 'settings' -and $S.editing -ne [string]$msg.item.id) { Set-RenameRow ([string]$msg.item.id) } }
      'remove' { $S.items.Remove([string]$msg.id); Render-All }
      'groups' { $S.groups = @($msg.groups); $S.mode = [string]$msg.mode; if ($S.expanded -and $S.view -eq 'list') { Render-Panel } }
      'history' { $S.history = @($msg.rows); if ($S.expanded -and $S.view -eq 'list') { Render-Panel } }
      # The worker already muted/rate-limited `sound`; the macOS names map to the closest Windows system sound.
      'peek' {
        if ($msg.sound) {
          try {
            $n = switch ([string]$msg.sound) { 'Basso' { [System.Media.SystemSounds]::Hand } 'Glass' { [System.Media.SystemSounds]::Asterisk } default { [System.Media.SystemSounds]::Exclamation } }
            $n.Play()
          } catch { [Console]::Error.WriteLine("island sound: $_") }
        }
      }
      'ping' { Send-Json @{ type = 'pong'; seq = $msg.seq } }
      # A toast takes the footer's place for a few seconds (3 s with 撤销, as on macOS), then the footer returns.
      'toast' {
        $S.toast = [string]$msg.text; $S.toastUndo = [bool]$msg.undo
        if ($script:toastTimer) { $script:toastTimer.Stop() }
        $script:toastTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:toastTimer.Interval = [System.TimeSpan]::FromSeconds($(if ($S.toastUndo) { 3 } else { 2 }))
        $script:toastTimer.add_Tick({ $script:toastTimer.Stop(); $S.toast = ''; if ($S.expanded -and $S.view -eq 'list') { Render-Panel } })
        $script:toastTimer.Start()
        if ($S.expanded -and $S.view -eq 'list') { Render-Panel }
      }
      'reset' { $S.items.Clear(); $S.groups = @(); $S.history = @(); $S.summary = $null; $S.editing = $null; $S.editBox = $null; Render-All; if ($S.expanded -and $S.view -eq 'settings') { Render-Panel } }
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
$hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($w)).Handle
Set-NoActivate $true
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