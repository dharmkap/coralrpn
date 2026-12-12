package com.coralrpn.calculator

import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb

class MainActivity : ComponentActivity() {
    private val vm: CalculatorViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val prefs by vm.prefs.values.collectAsStateWithLifecycle()
            val dark = when (prefs.theme) {
                AppPrefs.Theme.System -> isSystemInDarkTheme()
                AppPrefs.Theme.Light -> false
                AppPrefs.Theme.Dark -> true
            }
            // Status and navigation bar icons follow the app's theme, not only the phone's.
            DisposableEffect(dark) {
                val style = SystemBarStyle.auto(Color.Transparent.toArgb(), Color.Transparent.toArgb()) { dark }
                enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
                // No white scrim behind 3-button navigation: the keypad deck runs to the bottom edge, as on
                // iOS, and the bar's icons already follow the theme.
                if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
                onDispose {}
            }
            CoralTheme(dark) { CalculatorScreen(vm) }
        }
    }

    // Android may end the process any time after this, so save now.
    override fun onStop() {
        super.onStop()
        vm.save()
    }
}

// iOS's colours: the Fountain Pen Blue accent (AccentColor) on the light titanium / dark graphite
// chassis of CoralTheme.swift. Surface containers are set too, or sheets and menus turn Material lavender.
private val LightColors = lightColorScheme(
    primary = Color(0xFF2A55A0), onPrimary = Color.White,
    primaryContainer = Color(0xFFD6E0F2), onPrimaryContainer = Color(0xFF14305F),
    secondaryContainer = Color(0xFFCDDBEC), onSecondaryContainer = Color(0xFF142E57),
    background = Color(0xFFE4E7EB), onBackground = Color(0xFF15181F),
    surface = Color(0xFFF2F4F7), onSurface = Color(0xFF15181F),
    surfaceVariant = Color(0xFFD2D6DC), onSurfaceVariant = Color(0xFF4F5663),
    surfaceContainerLowest = Color.White, surfaceContainerLow = Color(0xFFF2F4F7),
    surfaceContainer = Color(0xFFEBEDF1), surfaceContainerHigh = Color(0xFFE2E5EA), surfaceContainerHighest = Color(0xFFD8DCE2),
    outline = Color(0xFFA9B0BB), outlineVariant = Color(0xFFC9CED6),
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF6B93DE), onPrimary = Color(0xFF0E1A33),
    primaryContainer = Color(0xFF243A63), onPrimaryContainer = Color(0xFFD6E2FA),
    secondaryContainer = Color(0xFF2E3D55), onSecondaryContainer = Color(0xFFD1E2FF),
    background = Color(0xFF151719), onBackground = Color(0xFFF2F3F5),
    surface = Color(0xFF1C1F23), onSurface = Color(0xFFF2F3F5),
    surfaceVariant = Color(0xFF2A2D33), onSurfaceVariant = Color(0xFFAEB4BE),
    surfaceContainerLowest = Color(0xFF0F1113), surfaceContainerLow = Color(0xFF1C1F23),
    surfaceContainer = Color(0xFF202327), surfaceContainerHigh = Color(0xFF282B30), surfaceContainerHighest = Color(0xFF32363C),
    outline = Color(0xFF5A606B), outlineVariant = Color(0xFF3A3E45),
)

@Composable
fun CoralTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (dark) DarkColors else LightColors, content = content)
}
