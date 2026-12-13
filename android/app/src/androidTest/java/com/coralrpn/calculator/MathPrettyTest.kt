package com.coralrpn.calculator

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/** The fraction and exponent parsers match iOS's MathPrettyView. */
@RunWith(AndroidJUnit4::class)
class MathPrettyTest {
    @Test
    fun fractions() {
        assertEquals(Fraction(false, "3", "4"), topLevelFraction("3/4"))
        assertEquals(Fraction(true, "15", "4"), topLevelFraction("-15/4"))
        assertEquals(Fraction(false, "15π + 8", "10"), topLevelFraction("(15π + 8)/10"))
        assertEquals(Fraction(false, "√2", "2"), topLevelFraction("√2/2"))
        assertEquals(null, topLevelFraction("1,024/3"))
        assertEquals(null, topLevelFraction("1/2/3"))
        assertEquals(null, topLevelFraction("1/2 + 1"))
        assertEquals(null, topLevelFraction("42"))
    }

    @Test
    fun exponents() {
        assertEquals(listOf(Segment("2", false), Segment("10", true)), exponentSegments("2^10"))
        assertEquals(listOf(Segment("x", false), Segment("n+1", true), Segment(" + 1", false)), exponentSegments("x^(n+1) + 1"))
        assertEquals(listOf(Segment("e", false), Segment("-3", true)), exponentSegments("e^-3"))
        assertEquals(listOf(Segment("12", false)), exponentSegments("12"))
    }
}
