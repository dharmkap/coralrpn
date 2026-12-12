package com.coralrpn.calculator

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

// Graph Paper palette with the Fountain Pen Blue accent: the same colours as the website and the iOS app.
private val LightColors = lightColorScheme(
    primary = Color(0xFF2A55A0), onPrimary = Color.White,
    secondaryContainer = Color(0xFFE8EEF8), onSecondaryContainer = Color(0xFF1F4686),
    background = Color(0xFFF4EFE3), onBackground = Color(0xFF1C2433),
    surface = Color(0xFFFBF8F1), onSurface = Color(0xFF1C2433),
    surfaceVariant = Color(0xFFE2DFCD), onSurfaceVariant = Color(0xFF525756),
    outline = Color(0xFFC9C3B4), outlineVariant = Color(0xFFDCD6C7),
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF6B93DE), onPrimary = Color(0xFF161B26),
    secondaryContainer = Color(0xFF2A3A57), onSecondaryContainer = Color(0xFFDCE6FA),
    background = Color(0xFF161B26), onBackground = Color(0xFFEFE9DC),
    surface = Color(0xFF1F2633), onSurface = Color(0xFFEFE9DC),
    surfaceVariant = Color(0xFF283041), onSurfaceVariant = Color(0xFFB4B0A5),
    outline = Color(0xFF4A5263), outlineVariant = Color(0xFF353D4E),
)

@Composable
fun CoralTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (dark) DarkColors else LightColors, content = content)
}
