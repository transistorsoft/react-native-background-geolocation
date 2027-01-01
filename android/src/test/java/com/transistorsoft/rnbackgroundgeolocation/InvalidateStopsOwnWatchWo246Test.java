package com.transistorsoft.rnbackgroundgeolocation;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import android.Manifest;
import android.app.Application;
import android.location.LocationManager;

import com.facebook.react.bridge.BridgeReactContext;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.Promise;
import com.transistorsoft.locationmanager.adapter.BackgroundGeolocation;
import com.transistorsoft.locationmanager.location.TSLocationManager;

import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.annotation.Config;
import org.robolectric.shadow.api.Shadow;
import org.robolectric.shadows.ShadowApplication;
import org.robolectric.shadows.ShadowLocationManager;
import org.robolectric.shadows.ShadowLooper;

import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.ThreadPoolExecutor;

/**
 * (WO-246) The SDK runs one watchPosition per process, and it outlives React.  A module torn down by a React reload must
 * stop the watch it started, and only that one.
 *
 * The real module against the real SDK, whose hasActiveRequests() is true while a watch runs.
 */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 34)
public class InvalidateStopsOwnWatchWo246Test {

    private Application context;
    private Thread.UncaughtExceptionHandler originalHandler;

    @Before
    public void setUp() {
        originalHandler = Thread.getDefaultUncaughtExceptionHandler();
        context = RuntimeEnvironment.getApplication();
        final ShadowApplication app = Shadow.extract(context);
        app.grantPermissions(
                Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION);
        final ShadowLocationManager location = Shadow.extract(context.getSystemService(LocationManager.class));
        location.setLocationEnabled(true);
        location.setProviderEnabled(LocationManager.GPS_PROVIDER, true);
    }

    @After
    public void tearDown() {
        Thread.setDefaultUncaughtExceptionHandler(originalHandler);
    }

    /** One test for all: the SDK's singletons outlive a test, tied to its Application, and only the SDK can reset them. */
    @Test
    public void test_wo_246_invalidateStopsOnlyItsOwnWatch() throws Exception {
        // 1. New Architecture order: the old module is invalidated, then the new one starts.
        final RNBackgroundGeolocationModule first = module();
        assertEquals("resolve", watch(first));
        assertTrue("precondition: the watch runs", watching());
        first.invalidate();
        assertFalse("the reload stops the old module's watch", watching());

        // 2. Old-architecture order: the new module's watch runs before the old module is invalidated, on another thread.
        final RNBackgroundGeolocationModule second = module();
        watch(second);
        final RNBackgroundGeolocationModule third = module();
        watch(third);
        second.invalidate();
        assertTrue("a late invalidate() keeps the new module's watch", watching());

        // 3. A module that started no watch stops none.
        module().invalidate();
        assertTrue("it is not this module's", watching());

        // 4. A call from the old JavaScript after the teardown starts nothing.
        third.invalidate();
        assertFalse(watching());
        assertEquals("reject", watch(third));
        assertFalse("nothing could stop that watch", watching());
    }

    private RNBackgroundGeolocationModule module() {
        return new RNBackgroundGeolocationModule(new BridgeReactContext(context));
    }

    /** What the promise did. */
    private String watch(RNBackgroundGeolocationModule module) throws Exception {
        final List<String> answers = new ArrayList<>();
        // Not PromiseImpl: its reject() builds a WritableNativeMap, which needs React Native's native library.
        final Promise promise = (Promise) Proxy.newProxyInstance(Promise.class.getClassLoader(), new Class<?>[]{Promise.class},
                (proxy, method, args) -> {
                    answers.add(method.getName());
                    return null;
                });
        module.watchPosition(new JavaOnlyMap(), promise);
        settle();
        assertEquals(Arrays.toString(answers.toArray()), 1, answers.size());
        return answers.get(0);
    }

    private boolean watching() throws Exception {
        settle();
        return TSLocationManager.getInstance(context).hasActiveRequests();
    }

    /** The SDK starts a watch on its thread pool. */
    private static void settle() throws Exception {
        final ThreadPoolExecutor pool = (ThreadPoolExecutor) BackgroundGeolocation.getThreadPool();
        for (int i = 0; i < 500 && pool.getCompletedTaskCount() < pool.getTaskCount(); i++) {
            Thread.sleep(10);
            ShadowLooper.idleMainLooper();
        }
        ShadowLooper.idleMainLooper();
    }
}
