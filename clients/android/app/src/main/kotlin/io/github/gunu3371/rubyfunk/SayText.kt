package io.github.gunu3371.rubyfunk

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import io.github.gunu3371.rubyfunk.kit.Say

/** This line in the screen's language. Reads the configuration, so a language change recomposes. */
@Composable
internal fun Say.asString(): String {
    LocalConfiguration.current
    return words(LocalContext.current.resources)
}
