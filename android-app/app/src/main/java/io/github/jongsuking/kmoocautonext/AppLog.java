package io.github.jongsuking.kmoocautonext;

import android.content.Context;
import android.util.Log;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 동작 기록. 앱 안의 파일에만 남기고, 메뉴의 "기록 보기"에서 볼 수 있다. */
final class AppLog {
    private static final String TAG = "KMOOCAutoNext";
    private static final long MAX_BYTES = 1_000_000;
    private static final int SHOW_CHARS = 60_000;

    private final File file;
    private final SimpleDateFormat stamp = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US);

    AppLog(Context context) {
        file = new File(context.getFilesDir(), "app.log");
        if (file.length() > MAX_BYTES && !file.delete()) {
            Log.w(TAG, "기록 파일을 비우지 못함");
        }
    }

    synchronized void write(String text) {
        if (BuildConfig.DEBUG) {
            Log.i(TAG, text);
        }
        try (FileOutputStream out = new FileOutputStream(file, true)) {
            out.write((stamp.format(new Date()) + " " + text + "\n").getBytes(StandardCharsets.UTF_8));
        } catch (IOException e) {
            Log.w(TAG, "기록하지 못함", e);
        }
    }

    /** 끝부분만 돌려준다. */
    synchronized String read() {
        try {
            String all = new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8);
            return all.length() > SHOW_CHARS ? all.substring(all.length() - SHOW_CHARS) : all;
        } catch (IOException e) {
            return "";
        }
    }
}
