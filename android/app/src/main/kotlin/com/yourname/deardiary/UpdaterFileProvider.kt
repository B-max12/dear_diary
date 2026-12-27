package com.yourname.deardiary

import androidx.core.content.FileProvider

/**
 * Dedicated FileProvider subclass strictly scoped to `cacheDir/updates/`
 * (`res/xml/updater_file_paths.xml`) so third-party Flutter plugins can never
 * collide with our updater manifest entry.
 */
class UpdaterFileProvider : FileProvider()
