package br.com.preglac.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val PregLacColorScheme = lightColorScheme(
    primary = Color(0xFF1E5A7A),
    onPrimary = Color(0xFFFFFFFF),
    secondary = Color(0xFF4C6A5E),
    onSecondary = Color(0xFFFFFFFF),
    tertiary = Color(0xFFB56A3B),
    background = Color(0xFFF9F6F0),
    onBackground = Color(0xFF1D1B1A),
    surface = Color(0xFFFFFFFF),
    onSurface = Color(0xFF1D1B1A),
    surfaceVariant = Color(0xFFE2EBF0),
    onSurfaceVariant = Color(0xFF263A43),
    outline = Color(0xFF61727B)
)

@Composable
fun PregLacTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = PregLacColorScheme,
        typography = Typography(),
        content = content
    )
}
