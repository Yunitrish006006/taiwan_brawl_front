// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package com.yunitrish.taiwanbrawl;

import androidx.annotation.CallSuper;
import com.google.android.play.core.splitcompat.SplitCompatApplication;
import io.flutter.FlutterInjector;


/** Installs the Flutter loading-unit manager backed by Play Feature Delivery 2.x. */
public class GameSplitApplication extends SplitCompatApplication {
  @Override
  @CallSuper
  public void onCreate() {
    super.onCreate();
    GameSplitComponentManager deferredComponentManager =
        new GameSplitComponentManager(this, null);
    FlutterInjector.setInstance(
        new FlutterInjector.Builder()
            .setDeferredComponentManager(deferredComponentManager)
            .build());
  }
}
