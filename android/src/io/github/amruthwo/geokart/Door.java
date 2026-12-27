package io.github.amruthwo.geokart;

import android.content.Context;

/** Where Android unpacked the program from the rtc folder. */
public final class Door {
	private Door() {}

	public static String path(Context context) {
		return context.getApplicationInfo().nativeLibraryDir + "/libgeokart_door.so";
	}
}
