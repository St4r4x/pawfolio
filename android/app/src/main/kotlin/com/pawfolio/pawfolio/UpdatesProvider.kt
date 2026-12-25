package com.pawfolio.pawfolio

import androidx.core.content.FileProvider

/** Under a name of its own: two plugins declaring the same provider would clash. */
class UpdatesProvider : FileProvider()
