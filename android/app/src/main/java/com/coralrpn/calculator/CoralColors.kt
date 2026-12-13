package com.coralrpn.calculator

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance

/** iOS's CoralTheme.swift: light titanium / dark graphite chassis, ivory LCD, colour-grouped keycaps. */
internal class CoralColors(val dark: Boolean) {
    private fun c(light: Color, dark: Color) = if (this.dark) dark else light

    val chassis = c(rgb(0.895f, 0.905f, 0.920f), rgb(0.082f, 0.088f, 0.098f))
    /** Toolbar and palette pills: the selected segment and the track. */
    val pillSelected = c(Color.White, rgb(0.215f, 0.228f, 0.252f))
    val pillTrack = c(rgb(0.825f, 0.840f, 0.862f), rgb(0.125f, 0.132f, 0.148f))
    val pillInk = c(rgb(0.10f, 0.12f, 0.16f), Color(0xFAFFFFFF))
    val keyBorder = c(Color(0x1A000000), Color(0x17FFFFFF))
    val deckDivider = c(Color(0x1C000000), Color(0x17FFFFFF))
    /** The keypad's faceplate, darker than the chassis around the display. */
    val deckTop = c(rgb(0.845f, 0.858f, 0.880f), rgb(0.165f, 0.174f, 0.190f))
    val deckBottom = c(rgb(0.785f, 0.802f, 0.828f), rgb(0.112f, 0.118f, 0.132f))

    val amber = c(rgb(0.62f, 0.33f, 0f), rgb(0.965f, 0.675f, 0.19f))
    val amberBright = c(rgb(0.76f, 0.41f, 0f), rgb(1f, 0.80f, 0.34f))

    // The LCD is ivory in both themes, as on iOS.
    val lcdTop = rgb(0.862f, 0.858f, 0.824f)
    val lcdBottom = rgb(0.820f, 0.816f, 0.780f)
    // iOS's WP-34S sage LCD.
    val lcdSageTop = rgb(0.788f, 0.835f, 0.725f)
    val lcdSageBottom = rgb(0.735f, 0.788f, 0.672f)
    val lcdBezel = c(rgb(0.36f, 0.39f, 0.43f), rgb(0.11f, 0.118f, 0.130f))
    val lcdInk = rgb(0.07f, 0.08f, 0.09f)
    val lcdSecondaryInk = rgb(0.24f, 0.26f, 0.27f)
    val lcdMutedInk = rgb(0.42f, 0.44f, 0.43f)
    val lcdAccentInk = rgb(0.68f, 0.18f, 0.12f)
    val lcdDivider = Color(0x29000000)
    val lcdChipFill = Color(0x14000000)

    /** A keycap's top-to-bottom gradient and its glyph colour. */
    class Cap(val gradient: List<Color>, val glyph: Color)

    fun cap(style: KeyStyle): Cap = when (style) {
        KeyStyle.Digit -> Cap(
            c3(rgb(1f, 1f, 1f), rgb(0.962f, 0.966f, 0.974f), rgb(0.905f, 0.914f, 0.928f),
                rgb(0.165f, 0.172f, 0.188f), rgb(0.118f, 0.124f, 0.138f), rgb(0.082f, 0.086f, 0.098f)),
            c(rgb(0.08f, 0.095f, 0.12f), Color(0xFAFFFFFF)))
        KeyStyle.Function -> Cap(
            c3(rgb(0.905f, 0.918f, 0.938f), rgb(0.848f, 0.865f, 0.890f), rgb(0.780f, 0.800f, 0.830f),
                rgb(0.345f, 0.365f, 0.402f), rgb(0.278f, 0.296f, 0.330f), rgb(0.218f, 0.234f, 0.264f)),
            c(rgb(0.10f, 0.12f, 0.16f), rgb(0.97f, 0.97f, 0.97f)))
        KeyStyle.Trig -> Cap(
            c3(rgb(0.815f, 0.900f, 0.880f), rgb(0.745f, 0.845f, 0.822f), rgb(0.665f, 0.778f, 0.752f),
                rgb(0.185f, 0.325f, 0.305f), rgb(0.142f, 0.258f, 0.242f), rgb(0.105f, 0.198f, 0.186f)),
            c(rgb(0.06f, 0.22f, 0.19f), rgb(0.80f, 0.97f, 0.93f)))
        KeyStyle.Power -> Cap(
            c3(rgb(0.922f, 0.885f, 0.828f), rgb(0.865f, 0.820f, 0.752f), rgb(0.795f, 0.742f, 0.665f),
                rgb(0.355f, 0.295f, 0.230f), rgb(0.285f, 0.235f, 0.182f), rgb(0.220f, 0.180f, 0.138f)),
            c(rgb(0.22f, 0.15f, 0.07f), rgb(0.99f, 0.93f, 0.82f)))
        KeyStyle.Memory -> Cap(
            c3(rgb(0.805f, 0.858f, 0.925f), rgb(0.732f, 0.795f, 0.878f), rgb(0.652f, 0.722f, 0.818f),
                rgb(0.235f, 0.305f, 0.410f), rgb(0.182f, 0.242f, 0.332f), rgb(0.138f, 0.188f, 0.264f)),
            c(rgb(0.08f, 0.18f, 0.34f), rgb(0.82f, 0.91f, 1f)))
        KeyStyle.Operator -> Cap(
            c3(rgb(0.835f, 0.855f, 0.885f), rgb(0.768f, 0.792f, 0.828f), rgb(0.695f, 0.722f, 0.764f),
                rgb(0.345f, 0.368f, 0.408f), rgb(0.278f, 0.298f, 0.335f), rgb(0.218f, 0.236f, 0.268f)),
            c(rgb(0.10f, 0.12f, 0.16f), Color(0xFAFFFFFF)))
        KeyStyle.Clear -> Cap(
            c3(rgb(0.915f, 0.825f, 0.830f), rgb(0.862f, 0.758f, 0.765f), rgb(0.798f, 0.682f, 0.690f),
                rgb(0.47f, 0.245f, 0.255f), rgb(0.38f, 0.185f, 0.198f), rgb(0.29f, 0.135f, 0.148f)),
            c(rgb(0.38f, 0.09f, 0.11f), rgb(0.98f, 0.98f, 0.98f)))
        KeyStyle.Shift -> Cap(listOf(rgb(1f, 0.78f, 0.20f), rgb(0.96f, 0.64f, 0.08f), rgb(0.83f, 0.49f, 0.03f)), rgb(0.14f, 0.08f, 0.01f))
        KeyStyle.Primary -> Cap(listOf(rgb(0.21f, 0.22f, 0.24f), rgb(0.12f, 0.13f, 0.145f), rgb(0.055f, 0.06f, 0.07f)), Color.White)
    }

    private fun c3(l1: Color, l2: Color, l3: Color, d1: Color, d2: Color, d3: Color) = if (dark) listOf(d1, d2, d3) else listOf(l1, l2, l3)

    companion object {
        private fun rgb(r: Float, g: Float, b: Float) = Color(r, g, b)
        private val Light = CoralColors(false)
        private val Dark = CoralColors(true)

        /** The palette for the current Material theme. */
        val current: CoralColors
            @Composable @ReadOnlyComposable get() = if (MaterialTheme.colorScheme.background.luminance() < 0.5f) Dark else Light
    }
}
