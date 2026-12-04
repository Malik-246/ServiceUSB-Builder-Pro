# =====================================================================
#  ServiceUSB Studio PRO — Windows GUI (WPF Bento Cockpit + Mica Aurora)
#  Запускать через Start-GUI.bat
# =====================================================================

$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
Get-ChildItem $Here -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinConsoleHelper {
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
}
"@ -ErrorAction SilentlyContinue

try {
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
    Add-Type -AssemblyName System.Windows.Forms

    $CfgPath       = Join-Path $Here 'tools.json'
    $ScriptPath    = Join-Path $Here 'Build-ServiceUSB.ps1'
    $SessionPath   = Join-Path $Here 'last-session.json'
    $StatusPath    = Join-Path $Here 'live-status.json'
    $PauseFlagPath = Join-Path $Here 'pause.flag'
    $HandbookPath  = Join-Path $Here 'Справочник сервисника.html'

    [xml]$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ServiceUSB Studio PRO — Сборщик флешки сервисника"
        Height="780" Width="1180" MinHeight="680" MinWidth="980"
        WindowStartupLocation="CenterScreen"
        Foreground="#F8FAFC" FontFamily="Segoe UI">
    <Window.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#060B18" Offset="0"/>
            <GradientStop Color="#0B1733" Offset="0.52"/>
            <GradientStop Color="#09233B" Offset="1"/>
        </LinearGradientBrush>
    </Window.Background>
    <Window.Resources>
        <Style x:Key="TactileBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#BA172745"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="15,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="17"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#D8243A64"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.86"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.42"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#7DD3FC"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#38BDF8" Offset="0"/>
                        <GradientStop Color="#2563EB" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                Padding="{TemplateBinding Padding}">
                            <Border.Effect>
                                <DropShadowEffect Color="#38BDF8" BlurRadius="16" ShadowDepth="0" Opacity="0.42"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#BAE6FD"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="AmberBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#FCD34D"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#F59E0B" Offset="0"/>
                        <GradientStop Color="#D97706" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                Padding="{TemplateBinding Padding}">
                            <Border.Effect>
                                <DropShadowEffect Color="#F59E0B" BlurRadius="14" ShadowDepth="0" Opacity="0.35"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FDE68A"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="NavBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="Margin" Value="0,0,0,5"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="11"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#401E345A"/>
                                <Setter Property="Foreground" Value="#F8FAFC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCheck" TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="Box" Width="17" Height="17" CornerRadius="5"
                                    Background="#B8091224" BorderBrush="#476699" BorderThickness="1.2"
                                    VerticalAlignment="Center">
                                <Path x:Name="Tick" Data="M3,8.5 L6.5,12 L13.5,4.5" Stroke="#FFFFFF"
                                      StrokeThickness="2.1" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                                      Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter Margin="8,0,0,0" VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Box" Property="Background" Value="#2563EB"/>
                                <Setter TargetName="Box" Property="BorderBrush" Value="#60A5FA"/>
                                <Setter TargetName="Tick" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Box" Property="BorderBrush" Value="#7DD3FC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="#0E1933"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}" CornerRadius="6" Margin="3,1">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1E3A6A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#254C8A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCombo" TargetType="ComboBox">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#C8091224"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleBtn" Focusable="False"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="Bd" Background="#C8091224" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="26"/>
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" Data="M0,0 L4,4 L8,0" Stroke="#94A3B8" StrokeThickness="1.6"
                                                      HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="11,7,28,7" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                   AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border Background="#0E1933" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10"
                                        MinWidth="{TemplateBinding ActualWidth}" MaxHeight="260" Margin="0,4,0,0" Padding="2">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="GridViewColumnHeader">
            <Setter Property="Background" Value="#101D38"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="BorderBrush" Value="#263B5E"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="GridViewColumnHeader">
                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ListViewItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="#1E3050"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="4,6"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ListViewItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <GridViewRowPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#40223C6B"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#60254D8F"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid ClipToBounds="True">
        <!-- Ambient Mica Aurora Glows -->
        <Ellipse Width="640" Height="640" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="-180,-220,0,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#382563EB" Offset="0"/>
                    <GradientStop Color="#002563EB" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse Width="580" Height="580" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-160,-160,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#3006B6D4" Offset="0"/>
                    <GradientStop Color="#0006B6D4" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse Width="700" Height="420" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,-180" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#280E7490" Offset="0"/>
                    <GradientStop Color="#000E7490" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>

        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="210"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- LEFT SIDENAV RAIL -->
            <Border Grid.Column="0" Background="#B0070E20" BorderBrush="#263B5E" BorderThickness="0,0,1,0" Padding="14,18">
                <DockPanel LastChildFill="True">
                    <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="4,0,0,22">
                        <Border Width="36" Height="36" CornerRadius="10" Margin="0,0,10,0">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#38BDF8" Offset="0"/>
                                    <GradientStop Color="#2563EB" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <TextBlock Text="USB" FontSize="12" FontWeight="Bold" Foreground="#FFFFFF" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="ServiceUSB" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                            <TextBlock Text="Studio PRO" FontSize="11" Foreground="#7DD3FC"/>
                        </StackPanel>
                    </StackPanel>

                    <Border DockPanel.Dock="Bottom" Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="12" Padding="12">
                        <StackPanel>
                            <TextBlock Text="Выбрано в сборку" FontSize="11" Foreground="#94A3B8"/>
                            <TextBlock x:Name="LblSideCount" Text="42 из 44" FontSize="16" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,3,0,1"/>
                            <TextBlock x:Name="LblSideSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="SemiBold" Foreground="#38BDF8"/>
                        </StackPanel>
                    </Border>

                    <StackPanel DockPanel.Dock="Top">
                        <Button x:Name="NavOverview" Style="{StaticResource NavBtn}" Content="Обзор · Bento"/>
                        <Button x:Name="NavCatalog" Style="{StaticResource NavBtn}" Content="Каталог программ"/>
                        <Button x:Name="NavHandbook" Style="{StaticResource NavBtn}" Content="Справочник"/>
                    </StackPanel>
                </DockPanel>
            </Border>

            <!-- MAIN CONTENT COLUMN -->
            <Grid Grid.Column="1" Margin="20,16,20,16">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- TOP BAR -->
                <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                    <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock Text="ServiceUSB Studio" FontSize="16" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                        <TextBlock Text=" · " FontSize="16" Foreground="#475569"/>
                        <TextBlock x:Name="LblPageTitle" Text="Обзор" FontSize="16" FontWeight="Bold" Foreground="#38BDF8"/>
                    </StackPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="14" Padding="12,5" Margin="0,0,10,0">
                            <TextBlock x:Name="LblHeaderMeta" Text="42 шт. · 38.9 ГБ" FontSize="12" Foreground="#CBD5E1"/>
                        </Border>
                        <Button x:Name="BtnTestNotify" Style="{StaticResource TactileBtn}" Content="Тест сигнала" Padding="12,6" FontSize="12"/>
                    </StackPanel>
                </DockPanel>

                <!-- PAUSE / RESUME BANNER -->
                <Border x:Name="BrdResume" Grid.Row="1" Visibility="Collapsed" Background="#CC3B1A06" BorderBrush="#F59E0B" BorderThickness="1" CornerRadius="14" Padding="14,10" Margin="0,0,0,12">
                    <DockPanel LastChildFill="False">
                        <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                            <TextBlock Text="Найдена приостановленная сборка" FontSize="13" FontWeight="Bold" Foreground="#FDE68A"/>
                            <TextBlock x:Name="LblResumeInfo" Text="Готово к продолжению с сохранённых .part/.aria2 файлов" FontSize="12" Foreground="#FEF3C7" Margin="0,2,0,0"/>
                        </StackPanel>
                        <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                            <Button x:Name="BtnDiscardSession" Style="{StaticResource TactileBtn}" Content="Сбросить" Padding="12,6" Margin="0,0,8,0"/>
                            <Button x:Name="BtnResumeSession" Style="{StaticResource AmberBtn}" Content="Продолжить с места паузы" Padding="14,6"/>
                        </StackPanel>
                    </DockPanel>
                </Border>

                <!-- PAGE 1: BENTO COCKPIT -->
                <Grid x:Name="PnlOverview" Grid.Row="2" Visibility="Visible">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="1.18*"/>
                        <RowDefinition Height="1*"/>
                    </Grid.RowDefinitions>

                    <!-- ROW 1: 3 BENTO CARDS -->
                    <Grid Grid.Row="0" Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1.28*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1.08*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 1: HERO READINESS + TARGET -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Сборка флешки сервисника PRO" FontSize="12.5" FontWeight="SemiBold" Foreground="#94A3B8"/>
                                    <TextBlock DockPanel.Dock="Right" x:Name="LblHeroSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="Bold" Foreground="#38BDF8"/>
                                </DockPanel>
                                <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,6,0,6">
                                    <TextBlock x:Name="LblHeroPct" Text="61%" FontSize="36" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
                                    <StackPanel VerticalAlignment="Center" Margin="14,0,0,0">
                                        <TextBlock x:Name="LblHeroModules" Text="Активно 42 из 44 модулей" FontSize="12.5" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                                        <TextBlock Text="Рекомендуемая флешка: от 64 ГБ" FontSize="11" Foreground="#94A3B8" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </StackPanel>
                                <ProgressBar x:Name="PrgCapacity" Grid.Row="2" Height="6" Minimum="0" Maximum="100" Value="61" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,12"/>
                                <Grid Grid.Row="3" VerticalAlignment="Bottom">
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>
                                    <ComboBox x:Name="CmbMode" Grid.Row="0" Style="{StaticResource DarkCombo}" SelectedIndex="1" Margin="0,0,0,8">
                                        <ComboBoxItem Content="1 — Новая флешка (Ventoy + программы)" Tag="1"/>
                                        <ComboBoxItem Content="2 — Обновить программы на флешке с Ventoy" Tag="2"/>
                                        <ComboBoxItem Content="3 — Обновить только Ventoy" Tag="3"/>
                                        <ComboBoxItem Content="4 — Скачать в папку на ПК" Tag="4"/>
                                    </ComboBox>
                                    <Grid Grid.Row="1">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBox x:Name="TxtTarget" Grid.Column="0" Text="D:" Padding="10,7" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnRefreshDisks" Grid.Column="1" Style="{StaticResource TactileBtn}" Content="USB" Padding="11,6" FontSize="11.5" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnBrowseFolder" Grid.Column="2" Style="{StaticResource TactileBtn}" Content="Папка..." Padding="11,6" FontSize="11.5"/>
                                    </Grid>
                                    <TextBlock x:Name="LblTargetTitle" Visibility="Collapsed" Text="Цель"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <!-- CARD 2: WINDOWS 11 / 10 ISO & WINPE -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Windows 11/10 ISO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="Fido + aria2c" FontSize="11" FontWeight="SemiBold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Прямая автозагрузка образов и WinPE" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.7 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin11" Style="{StaticResource DarkCheck}" Content="Windows 11" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.0 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin10" Style="{StaticResource DarkCheck}" Content="Windows 10" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="4.3 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkStrelec" Style="{StaticResource DarkCheck}" Content="Sergei Strelec WinPE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkHirens" Style="{StaticResource DarkCheck}" Content="Hiren's BootCD PE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 3: OFFICE 2021 / 2024 OFFLINE -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Office 2021 / 2024 Офлайн" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="ODT x64" FontSize="11" FontWeight="SemiBold" Foreground="#FBBF24" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Полный автономный кэш + Установить_Офлайн.cmd" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11" Margin="0,0,0,10">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="2.9 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2021" Style="{StaticResource DarkCheck}" Content="Office 2021 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2021Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2024" Style="{StaticResource DarkCheck}" Content="Office 2024 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2024Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock Grid.Row="3" Text="Word, Excel, PowerPoint, Outlook без сети у клиента." FontSize="11" Foreground="#94A3B8" Margin="0,10,0,0"/>
                            </Grid>
                        </Border>
                    </Grid>

                    <!-- ROW 2: 3 BENTO CARDS -->
                    <Grid Grid.Row="1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 4: SDI / SDIO DRIVERPACKS -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Драйверпаки SDI / SDIO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock x:Name="LblDriverSize" DockPanel.Dock="Right" Text="+4.5 ГБ" FontSize="12" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Автоподкачка без ручных кликов в окне" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <TextBlock Text="Режим автоподкачки" FontSize="11" Foreground="#94A3B8" Margin="0,0,0,6"/>
                                    <ComboBox x:Name="CmbDriverPreset" Style="{StaticResource DarkCombo}">
                                        <ComboBoxItem Content="Сеть и базовый минимум (~4.5 ГБ)" Tag="network_essential"/>
                                        <ComboBoxItem Content="Выбранные категории" Tag="custom"/>
                                        <ComboBoxItem Content="Только для текущего ПК" Tag="missing_this_pc"/>
                                        <ComboBoxItem Content="Только индексы (~120 МБ)" Tag="indexes_only"/>
                                        <ComboBoxItem Content="Полный офлайн-пак (~42 ГБ)" Tag="full"/>
                                        <ComboBoxItem Content="Без паков (только оболочка)" Tag="none"/>
                                    </ComboBox>
                                </StackPanel>
                                <DockPanel Grid.Row="3" Margin="0,10,0,0" LastChildFill="False">
                                    <TextBlock x:Name="LblDriverEngine" DockPanel.Dock="Left" Text="Движок: SDIO" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                    <Button x:Name="BtnGoCatalog" DockPanel.Dock="Right" Style="{StaticResource TactileBtn}" Content="Каталог (44)" Padding="12,5" FontSize="11.5"/>
                                </DockPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 5: HANDBOOK + NOTIFICATIONS -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <TextBlock Grid.Row="0" Text="Справочник и уведомления" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Grid.Row="1" Text="Офлайн-база ремонта и оповещения о готовности" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Button x:Name="BtnHandbookCard" Style="{StaticResource TactileBtn}" HorizontalContentAlignment="Left" Padding="12,9" Margin="0,0,0,9">
                                        <StackPanel>
                                            <TextBlock Text="Справочник сервисника.html →" FontSize="12.5" FontWeight="Bold" Foreground="#7DD3FC"/>
                                            <TextBlock Text="BSOD, SMART, перегрев, вирусы, Office" FontSize="11" Foreground="#94A3B8" Margin="0,1,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <StackPanel>
                                            <CheckBox x:Name="ChkNotifyToast" Style="{StaticResource DarkCheck}" Content="Windows Toast при завершении" FontSize="12" Margin="0,0,0,6"/>
                                            <CheckBox x:Name="ChkNotifySound" Style="{StaticResource DarkCheck}" Content="Звуковой сигнал готовности" FontSize="12"/>
                                        </StackPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock x:Name="LblNotifyChannels" Grid.Row="3" Text="Каналы: Toast + Звук" FontSize="11" Foreground="#94A3B8" Margin="0,8,0,0"/>
                            </Grid>
                        </Border>

                        <!-- CARD 6: LIVE BUILD PROGRESS -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Поток сборки и докачка" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock x:Name="LblProgressPct" DockPanel.Dock="Right" Text="0%" FontSize="14" FontWeight="Bold" Foreground="#38BDF8"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Докачка curl -C -, aria2c и чекпоинт паузы" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <ProgressBar x:Name="PrgBuild" Height="10" Minimum="0" Maximum="100" Value="0" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,10"/>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,9">
                                        <TextBlock x:Name="LblProgressTask" Text="Готов к запуску. При паузе все .part/.aria2 файлы сохраняются." FontSize="11.5" Foreground="#CBD5E1" TextWrapping="Wrap"/>
                                    </Border>
                                </StackPanel>
                                <DockPanel Grid.Row="3" Margin="0,10,0,0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Автоматизировано 13 позиций" FontSize="11" Foreground="#94A3B8"/>
                                    <TextBlock DockPanel.Dock="Right" Text="curl -C - · aria2c" FontSize="11" Foreground="#7DD3FC"/>
                                </DockPanel>
                            </Grid>
                        </Border>
                    </Grid>
                </Grid>

                <!-- PAGE 2: FULL TOOL CATALOG -->
                <Border x:Name="PnlCatalog" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="Каталог программ (tools.json)" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center" Margin="0,0,14,0"/>
                                <TextBox x:Name="TxtSearch" Width="250" Padding="10,6" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,10,0"/>
                                <CheckBox x:Name="ChkOnlyEnabled" Style="{StaticResource DarkCheck}" Content="Только включённые" FontSize="12"/>
                            </StackPanel>
                            <TextBlock DockPanel.Dock="Right" Text="Все изменения сохраняются при нажатии «Сохранить» или «Запустить сборку»" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                        </DockPanel>
                        <ListView x:Name="LstTools" Grid.Row="1" Background="#B8081022" Foreground="#E2E8F0" BorderBrush="#2D456E" BorderThickness="1">
                            <ListView.View>
                                <GridView>
                                    <GridViewColumn Header="Вкл" Width="54">
                                        <GridViewColumn.CellTemplate>
                                            <DataTemplate>
                                                <CheckBox Style="{StaticResource DarkCheck}" IsChecked="{Binding enabled, Mode=TwoWay}"/>
                                            </DataTemplate>
                                        </GridViewColumn.CellTemplate>
                                    </GridViewColumn>
                                    <GridViewColumn Header="Название" Width="320" DisplayMemberBinding="{Binding name}"/>
                                    <GridViewColumn Header="Движок" Width="115" DisplayMemberBinding="{Binding type}"/>
                                    <GridViewColumn Header="Папка назначения" Width="320" DisplayMemberBinding="{Binding folder}"/>
                                </GridView>
                            </ListView.View>
                        </ListView>
                    </Grid>
                </Border>

                <!-- PAGE 3: BUILT-IN HANDBOOK PREVIEW -->
                <Border x:Name="PnlHandbook" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="18">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,14" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left">
                                <TextBlock Text="Справочник сервисника — диагностика и ремонт ПК" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Text="Автономное приложение «Справочник сервисника.html» автоматически копируется в корень флешки и работает без интернета." FontSize="12" Foreground="#94A3B8" Margin="0,2,0,0"/>
                            </StackPanel>
                            <Button x:Name="BtnOpenHandbookFull" DockPanel.Dock="Right" Style="{StaticResource PrimaryBtn}" Content="Открыть полный справочник" Padding="18,9"/>
                        </DockPanel>
                        <Grid Grid.Row="1">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <Border Grid.Row="0" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,10">
                                <StackPanel>
                                    <TextBlock Text="1. Синие экраны (BSOD) и сбои" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="BlueScreenView / WhoCrashed -> дамп памяти -> проверка ОЗУ в Memtest86+ (ISO\Memory) -> стресс-тест CPU/БП в OCCT + HWiNFO64." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="0" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock Text="2. Диски, SMART и восстановление" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="CrystalDiskInfo (переназначенные сектора, температура) -> Victoria / DMDE -> клонирование проблемного диска через Rescuezilla или Clonezilla." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,0">
                                <StackPanel>
                                    <TextBlock Text="3. Перегрев и артефакты видеокарты" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="DDU (полное удаление драйвера в безопасном режиме) -> проверка в GPU-Z + FurMark + HWiNFO (HotSpot, просадки +12V)." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14">
                                <StackPanel>
                                    <TextBlock Text="4. Установка ОС, драйверов и Office" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="Загрузка через Ventoy (Windows 11/10 ISO) -> автоподбор драйверов через SDIO/SDI без интернета -> Office 2021/2024 через Установить_Офлайн.cmd." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                        </Grid>
                    </Grid>
                </Border>

                <!-- FLOATING BOTTOM DOCK -->
                <Border Grid.Row="3" HorizontalAlignment="Center" Background="#CC0B152B" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="22" Padding="10,8" Margin="0,14,0,0">
                    <Border.Effect>
                        <DropShadowEffect Color="#000000" BlurRadius="24" ShadowDepth="6" Opacity="0.55"/>
                    </Border.Effect>
                    <StackPanel Orientation="Horizontal">
                        <Button x:Name="BtnRun" Style="{StaticResource PrimaryBtn}" Content="Запустить сборку" Padding="20,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnPause" Style="{StaticResource AmberBtn}" Content="Пауза" Padding="18,9" Margin="0,0,8,0" IsEnabled="False"/>
                        <Button x:Name="BtnOpenHandbook" Style="{StaticResource TactileBtn}" Content="Справочник" Padding="15,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnOpenFolder" Style="{StaticResource TactileBtn}" Content="Открыть папку" Padding="15,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnSave" Style="{StaticResource TactileBtn}" Content="Сохранить" Padding="15,9"/>
                    </StackPanel>
                </Border>
            </Grid>
        </Grid>
    </Grid>
</Window>
"@

    $Reader = New-Object System.Xml.XmlNodeReader $XAML
    $Window = [Windows.Markup.XamlReader]::Load($Reader)

    # Тёмная строка заголовка Windows 10/11 + скрытие консольного окна
    $Window.Add_SourceInitialized({
        try {
            $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $Window).Handle
            $dark = 1
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 20, [ref]$dark, 4) | Out-Null
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 19, [ref]$dark, 4) | Out-Null
        } catch {}
    })

    try {
        $consolePtr = [WinConsoleHelper]::GetConsoleWindow()
        if ($consolePtr -ne [IntPtr]::Zero) {
            [WinConsoleHelper]::ShowWindow($consolePtr, 0) | Out-Null
        }
    } catch {}

    $NavOverview       = $Window.FindName('NavOverview')
    $NavCatalog        = $Window.FindName('NavCatalog')
    $NavHandbook       = $Window.FindName('NavHandbook')
    $PnlOverview       = $Window.FindName('PnlOverview')
    $PnlCatalog        = $Window.FindName('PnlCatalog')
    $PnlHandbook       = $Window.FindName('PnlHandbook')
    $LblPageTitle      = $Window.FindName('LblPageTitle')
    $LblSideCount      = $Window.FindName('LblSideCount')
    $LblSideSize       = $Window.FindName('LblSideSize')
    $LblHeaderMeta     = $Window.FindName('LblHeaderMeta')

    $CmbMode           = $Window.FindName('CmbMode')
    $TxtTarget         = $Window.FindName('TxtTarget')
    $LblTargetTitle    = $Window.FindName('LblTargetTitle')
    $LblHeroPct        = $Window.FindName('LblHeroPct')
    $LblHeroModules    = $Window.FindName('LblHeroModules')
    $LblHeroSize       = $Window.FindName('LblHeroSize')
    $PrgCapacity       = $Window.FindName('PrgCapacity')

    $ChkWin11          = $Window.FindName('ChkWin11')
    $ChkWin10          = $Window.FindName('ChkWin10')
    $ChkStrelec        = $Window.FindName('ChkStrelec')
    $ChkHirens         = $Window.FindName('ChkHirens')
    $ChkOffice2021     = $Window.FindName('ChkOffice2021')
    $ChkOffice2024     = $Window.FindName('ChkOffice2024')

    $CmbDriverPreset   = $Window.FindName('CmbDriverPreset')
    $LblDriverSize     = $Window.FindName('LblDriverSize')
    $LblDriverEngine   = $Window.FindName('LblDriverEngine')
    $BtnGoCatalog      = $Window.FindName('BtnGoCatalog')
    $BtnHandbookCard   = $Window.FindName('BtnHandbookCard')
    $ChkNotifyToast    = $Window.FindName('ChkNotifyToast')
    $ChkNotifySound    = $Window.FindName('ChkNotifySound')
    $LblNotifyChannels = $Window.FindName('LblNotifyChannels')

    $TxtSearch         = $Window.FindName('TxtSearch')
    $ChkOnlyEnabled    = $Window.FindName('ChkOnlyEnabled')
    $LstTools          = $Window.FindName('LstTools')
    $BrdResume         = $Window.FindName('BrdResume')
    $LblResumeInfo     = $Window.FindName('LblResumeInfo')
    $BtnResumeSession  = $Window.FindName('BtnResumeSession')
    $BtnDiscardSession = $Window.FindName('BtnDiscardSession')
    $BtnRefreshDisks   = $Window.FindName('BtnRefreshDisks')
    $BtnBrowseFolder   = $Window.FindName('BtnBrowseFolder')
    $BtnOpenFolder     = $Window.FindName('BtnOpenFolder')
    $BtnOpenHandbook   = $Window.FindName('BtnOpenHandbook')
    $BtnOpenHandbookFull = $Window.FindName('BtnOpenHandbookFull')
    $BtnSave           = $Window.FindName('BtnSave')
    $BtnPause          = $Window.FindName('BtnPause')
    $BtnRun            = $Window.FindName('BtnRun')
    $BtnTestNotify     = $Window.FindName('BtnTestNotify')
    $PrgBuild          = $Window.FindName('PrgBuild')
    $LblProgressTask   = $Window.FindName('LblProgressTask')
    $LblProgressPct    = $Window.FindName('LblProgressPct')

    $cfg = Get-Content $CfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $script:IsSyncingUi = $false
    $script:BuildProcess = $null
    $script:SavedSession = $null

    function Set-ActiveNav($tabName) {
        $PnlOverview.Visibility = if ($tabName -eq 'overview') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlCatalog.Visibility  = if ($tabName -eq 'catalog') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlHandbook.Visibility = if ($tabName -eq 'handbook') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }

        $titleMap = @{ 'overview' = 'Обзор'; 'catalog' = 'Каталог программ'; 'handbook' = 'Справочник сервисника' }
        $LblPageTitle.Text = $titleMap[$tabName]

        $bc = New-Object System.Windows.Media.BrushConverter
        $activeBg = $bc.ConvertFromString('#3038BDF8')
        $activeBd = $bc.ConvertFromString('#7038BDF8')
        $activeFg = $bc.ConvertFromString('#FFFFFF')
        $idleBg   = [System.Windows.Media.Brushes]::Transparent
        $idleBd   = [System.Windows.Media.Brushes]::Transparent
        $idleFg   = $bc.ConvertFromString('#94A3B8')

        foreach ($pair in @(
            @($NavOverview, 'overview'),
            @($NavCatalog,  'catalog'),
            @($NavHandbook, 'handbook')
        )) {
            $b = $pair[0]
            if ($pair[1] -eq $tabName) {
                $b.Background = $activeBg; $b.BorderBrush = $activeBd; $b.Foreground = $activeFg
            } else {
                $b.Background = $idleBg; $b.BorderBrush = $idleBd; $b.Foreground = $idleFg
            }
        }
    }

    function Find-ToolByName($pattern) {
        return ($cfg.tools | Where-Object { $_.name -like $pattern } | Select-Object -First 1)
    }

    function Get-DriverPackMb {
        $p = if ($cfg.driver_packs -and $cfg.driver_packs.preset) { $cfg.driver_packs.preset } else { 'network_essential' }
        switch ($p) {
            'network_essential' { return 4600 }
            'custom'            { return 4600 }
            'missing_this_pc'   { return 1800 }
            'indexes_only'      { return 120 }
            'full'              { return 43000 }
            default             { return 0 }
        }
    }

    function Format-SizeRu($mbVal) {
        if ($mbVal -ge 1024) {
            return ('{0:N1} ГБ' -f ($mbVal / 1024))
        }
        return ('{0} МБ' -f [int]$mbVal)
    }

    function Refresh-CatalogList {
        $q = if ($TxtSearch.Text) { $TxtSearch.Text.Trim().ToLower() } else { '' }
        $onlyOn = [bool]$ChkOnlyEnabled.IsChecked
        $items = @($cfg.tools | Where-Object {
            $okEn = if ($onlyOn) { [bool]$_.enabled } else { $true }
            $okQ = if ($q) {
                ($_.name.ToLower().Contains($q)) -or ($_.folder.ToLower().Contains($q)) -or ($_.type.ToLower().Contains($q))
            } else { $true }
            $okEn -and $okQ
        })
        $LstTools.ItemsSource = $items
    }

    function Update-CockpitStats {
        $script:IsSyncingUi = $true
        try {
            $totalCount = @($cfg.tools).Count
            $enabledTools = @($cfg.tools | Where-Object { $_.enabled })
            $enabledCount = $enabledTools.Count
            $toolsMb = 0
            foreach ($t in $enabledTools) {
                if ($t.size_mb) { $toolsMb += [double]$t.size_mb } else { $toolsMb += 30 }
            }
            $dpMb = Get-DriverPackMb
            $totalMb = $toolsMb + $dpMb
            $sizeText = Format-SizeRu $totalMb
            $fillPct = [int][Math]::Min(100, [Math]::Round(($totalMb / 65536) * 100))

            $LblHeroPct.Text = "$fillPct%"
            $LblHeroModules.Text = "Активно $enabledCount из $totalCount модулей"
            $LblHeroSize.Text = $sizeText
            $PrgCapacity.Value = $fillPct
            $LblSideCount.Text = "$enabledCount из $totalCount"
            $LblSideSize.Text = $sizeText
            $LblHeaderMeta.Text = "$enabledCount шт. · $sizeText"
            $LblDriverSize.Text = '+' + (Format-SizeRu $dpMb)
            $BtnGoCatalog.Content = "Каталог ($totalCount)"

            $dpEng = if ($cfg.driver_packs -and $cfg.driver_packs.engine) { $cfg.driver_packs.engine.ToUpper() } else { 'SDIO' }
            $LblDriverEngine.Text = "Движок: $dpEng"

            $tW11 = Find-ToolByName 'Windows 11*'
            $tW10 = Find-ToolByName 'Windows 10*'
            $tStr = Find-ToolByName '*Strelec*'
            $tHir = Find-ToolByName '*Hiren*'
            $tO21 = Find-ToolByName '*Office 2021*'
            $tO24 = Find-ToolByName '*Office 2024*'

            if ($tW11) { $ChkWin11.IsChecked = [bool]$tW11.enabled }
            if ($tW10) { $ChkWin10.IsChecked = [bool]$tW10.enabled }
            if ($tStr) { $ChkStrelec.IsChecked = [bool]$tStr.enabled }
            if ($tHir) { $ChkHirens.IsChecked = [bool]$tHir.enabled }
            if ($tO21) { $ChkOffice2021.IsChecked = [bool]$tO21.enabled }
            if ($tO24) { $ChkOffice2024.IsChecked = [bool]$tO24.enabled }

            if ($cfg.driver_packs -and $cfg.driver_packs.preset) {
                for ($idx = 0; $idx -lt $CmbDriverPreset.Items.Count; $idx++) {
                    if ($CmbDriverPreset.Items[$idx].Tag -eq $cfg.driver_packs.preset) {
                        $CmbDriverPreset.SelectedIndex = $idx
                        break
                    }
                }
            }

            if ($cfg.notifications) {
                $ChkNotifyToast.IsChecked = [bool]$cfg.notifications.windows_toast
                $ChkNotifySound.IsChecked = [bool]$cfg.notifications.sound_chime
                $chs = @()
                if ($cfg.notifications.windows_toast) { $chs += 'Toast' }
                if ($cfg.notifications.sound_chime) { $chs += 'Звук' }
                if ($cfg.notifications.telegram_enabled) { $chs += 'Telegram' }
                if ($cfg.notifications.ntfy_enabled) { $chs += 'ntfy' }
                $LblNotifyChannels.Text = 'Каналы: ' + $(if ($chs.Count -gt 0) { $chs -join ' + ' } else { 'Отключены' })
            }
        } finally {
            $script:IsSyncingUi = $false
        }
    }

    $script:OnQuickToggle = {
        param($sender, $e)
        if ($script:IsSyncingUi) { return }
        $item = Find-ToolByName ([string]$sender.Tag)
        if ($item) {
            $item.enabled = [bool]$sender.IsChecked
            Update-CockpitStats
            Refresh-CatalogList
        }
    }

    function Bind-QuickToggle($chk, $pattern) {
        $chk.Tag = $pattern
        $chk.Add_Click($script:OnQuickToggle)
    }

    function Refresh-ResumeBanner {
        $script:SavedSession = $null
        if (Test-Path $SessionPath) {
            try {
                $s = Get-Content $SessionPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($s.status -eq 'paused' -and $s.target) {
                    $script:SavedSession = $s
                    $LblResumeInfo.Text = "Пауза $($s.pausedAt) · Путь: $($s.target) · Выполнено: $($s.doneCount) из $($s.totalCount) ($($s.lastTool))"
                    $BrdResume.Visibility = [System.Windows.Visibility]::Visible
                    return
                }
            } catch {}
        }
        $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed
    }

    function AutoDetect-Usb {
        $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB } | Select-Object -First 1)
        if ($vols.Count -gt 0) {
            $TxtTarget.Text = "$($vols[0].DriveLetter):"
            $LblProgressTask.Text = "Найдена USB-флешка: $($vols[0].DriveLetter): ($($vols[0].FileSystemLabel))"
            return $true
        }
        return $false
    }

    function Start-BuilderProcess($modeVal, $targetVal, $isResumeRun) {
        if (Test-Path $PauseFlagPath) { Remove-Item $PauseFlagPath -Force -ErrorAction SilentlyContinue }
        if (Test-Path $StatusPath) { Remove-Item $StatusPath -Force -ErrorAction SilentlyContinue }
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8

        $argsList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $ScriptPath + '"'), '-Mode', $modeVal)
        if ($modeVal -eq '2' -and $targetVal) { $argsList += @('-TargetDrive', ('"' + $targetVal + '"')) }
        if ($modeVal -eq '4' -and $targetVal) { $argsList += @('-TargetPath', ('"' + $targetVal + '"')) }
        if ($isResumeRun) { $argsList += @('-Resume', '-NoPrompt') }

        $script:BuildProcess = Start-Process powershell.exe -ArgumentList $argsList -PassThru
        $BtnRun.IsEnabled = $false
        $BtnPause.IsEnabled = $true
        $PrgBuild.Value = 2
        $LblProgressPct.Text = '2%'
        $LblProgressTask.Text = "Сборка запущена в $targetVal... Можно нажать «Пауза» в любой момент."
    }

    function Open-HandbookFile {
        if (Test-Path $HandbookPath) {
            Start-Process $HandbookPath
        } else {
            $LblProgressTask.Text = 'Файл «Справочник сервисника.html» не найден рядом со скриптом.'
        }
    }

    Set-ActiveNav 'overview'
    Refresh-CatalogList
    Update-CockpitStats
    Refresh-ResumeBanner
    if ((($CmbMode.SelectedItem).Tag) -ne '4') {
        AutoDetect-Usb | Out-Null
    }

    $NavOverview.Add_Click({ Set-ActiveNav 'overview' })
    $NavCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $NavHandbook.Add_Click({ Set-ActiveNav 'handbook' })
    $BtnGoCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $BtnHandbookCard.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbook.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbookFull.Add_Click({ Open-HandbookFile })

    Bind-QuickToggle $ChkWin11 'Windows 11*'
    Bind-QuickToggle $ChkWin10 'Windows 10*'
    Bind-QuickToggle $ChkStrelec '*Strelec*'
    Bind-QuickToggle $ChkHirens '*Hiren*'
    Bind-QuickToggle $ChkOffice2021 '*Office 2021*'
    Bind-QuickToggle $ChkOffice2024 '*Office 2024*'

    $CmbDriverPreset.Add_SelectionChanged({
        if ($script:IsSyncingUi) { return }
        if ($CmbDriverPreset.SelectedItem -and $cfg.driver_packs) {
            $cfg.driver_packs.preset = [string]$CmbDriverPreset.SelectedItem.Tag
            Update-CockpitStats
        }
    })

    $ChkNotifyToast.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.windows_toast = [bool]$ChkNotifyToast.IsChecked
        Update-CockpitStats
    })
    $ChkNotifySound.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.sound_chime = [bool]$ChkNotifySound.IsChecked
        Update-CockpitStats
    })

    $TxtSearch.Add_TextChanged({ Refresh-CatalogList })
    $ChkOnlyEnabled.Add_Click({ Refresh-CatalogList })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::CheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::UncheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })

    $CmbMode.Add_SelectionChanged({
        $m = ($CmbMode.SelectedItem).Tag
        if ($m -eq '4') {
            $LblTargetTitle.Text = 'Папка для сохранения на ПК'
            if ($TxtTarget.Text -match '^[A-Z]:?$') {
                $TxtTarget.Text = 'C:\ServiceUSB'
            }
        } else {
            $LblTargetTitle.Text = 'Целевой USB-диск (буква флешки)'
            if (-not ($TxtTarget.Text -match '^[A-Z]:?$')) {
                if (-not (AutoDetect-Usb)) { $TxtTarget.Text = 'D:' }
            }
        }
    })

    $BtnRefreshDisks.Add_Click({
        if (-not (AutoDetect-Usb)) {
            $LblProgressTask.Text = 'Съёмные USB-диски не найдены. Подключите флешку или выберите режим 4.'
        }
    })

    $BtnBrowseFolder.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Выберите папку для сохранения файлов сборки (режим 4)'
        $dlg.ShowNewFolderButton = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $TxtTarget.Text = $dlg.SelectedPath
            $CmbMode.SelectedIndex = 3
            $LblProgressTask.Text = "Выбрана папка: $($dlg.SelectedPath)"
        }
    })

    $BtnOpenFolder.Add_Click({
        $tPath = $TxtTarget.Text.Trim()
        if ($tPath -and (Test-Path $tPath)) {
            Start-Process explorer.exe $tPath
        } else {
            Start-Process explorer.exe $Here
        }
    })

    $BtnSave.Add_Click({
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8
        $LblProgressTask.Text = 'Конфигурация сохранена в tools.json.'
    })

    $BtnTestNotify.Add_Click({
        [System.Media.SystemSounds]::Asterisk.Play()
        $LblProgressTask.Text = 'Тестовый звуковой сигнал отправлен.'
    })

    $BtnPause.Add_Click({
        'pause' | Set-Content $PauseFlagPath -Encoding ASCII
        $BtnPause.IsEnabled = $false
        $LblProgressTask.Text = 'Пауза запрошена — сохраняю текущий .part файл и чекпоинт session.json...'
    })

    $BtnDiscardSession.Add_Click({
        if (Test-Path $SessionPath) { Remove-Item $SessionPath -Force -ErrorAction SilentlyContinue }
        Refresh-ResumeBanner
        $LblProgressTask.Text = 'Сохранённый чекпоинт паузы сброшен.'
    })

    $BtnResumeSession.Add_Click({
        if ($script:SavedSession) {
            $rMode = if ($script:SavedSession.mode -eq '4') { '4' } else { '2' }
            $rTarget = [string]$script:SavedSession.target
            $CmbMode.SelectedIndex = if ($rMode -eq '4') { 3 } else { 1 }
            $TxtTarget.Text = $rTarget
            Start-BuilderProcess $rMode $rTarget $true
        }
    })

    $BtnRun.Add_Click({
        $selectedMode = ($CmbMode.SelectedItem).Tag
        $targetVal = $TxtTarget.Text.Trim()
        Start-BuilderProcess $selectedMode $targetVal $false
    })

    $Timer = New-Object System.Windows.Threading.DispatcherTimer
    $Timer.Interval = [TimeSpan]::FromMilliseconds(600)
    $Timer.Add_Tick({
        if (Test-Path $StatusPath) {
            try {
                $st = Get-Content $StatusPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $PrgBuild.Value = [double]$st.percent
                $LblProgressPct.Text = "$($st.percent)%"
                if ($st.state -eq 'paused') {
                    $LblProgressTask.Text = "Сборка на паузе ($($st.doneCount)/$($st.totalCount)) — можно выключать компьютер."
                } elseif ($st.state -eq 'completed') {
                    $LblProgressTask.Text = "Сборка полностью завершена ($($st.doneCount)/$($st.totalCount))!"
                } else {
                    $LblProgressTask.Text = "Обработка: $($st.current) ($($st.doneCount)/$($st.totalCount))"
                }
            } catch {}
        }

        if ($script:BuildProcess -ne $null -and $script:BuildProcess.HasExited) {
            $script:BuildProcess = $null
            $BtnRun.IsEnabled = $true
            $BtnPause.IsEnabled = $false
            Refresh-ResumeBanner
        }
    })
    $Timer.Start()

    $Window.ShowDialog() | Out-Null
    $Timer.Stop()
} catch {
    $errText = $_.Exception.ToString()
    try {
        [System.Windows.MessageBox]::Show("Ошибка запуска ServiceUSB Builder PRO:`n`n$errText", 'ServiceUSB Builder PRO', 'OK', 'Error') | Out-Null
    } catch {
        Write-Host ""
        Write-Host "[ОШИБКА ЗАПУСКА GUI]" -ForegroundColor Red
        Write-Host $errText -ForegroundColor Yellow
        Read-Host "Нажмите Enter для выхода"
    }
    exit 1
}
