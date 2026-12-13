package com.roxslob.game;

import androidx.core.content.FileProvider;

/** Own subclass so it does not clash with the FileProvider that ships in the Godot library. */
public class RoxFileProvider extends FileProvider {}
