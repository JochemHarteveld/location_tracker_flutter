package com.example.location_app_demo

import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class LocationServiceManager : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    companion object {
        private const val CHANNEL_NAME = "com.example.location_app_demo/location_service"
        private const val TAG = "LocationServiceManager"
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startNativeLocationService" -> {
                startLocationService()
                result.success(true)
            }
            "stopNativeLocationService" -> {
                stopLocationService()
                result.success(true)
            }
            "getStoredLocations" -> {
                val locations = getStoredLocations()
                result.success(locations)
            }
            else -> {
                result.notImplemented()
            }
        }
    }

    private fun startLocationService() {
        Log.d(TAG, "Starting native location service")
        val intent = Intent(context, LocationService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(intent)
        } else {
            context.startService(intent)
        }
    }

    private fun stopLocationService() {
        Log.d(TAG, "Stopping native location service")
        val intent = Intent(context, LocationService::class.java)
        context.stopService(intent)
    }

    private fun getStoredLocations(): Map<String, Any?> {
        val prefs = context.getSharedPreferences("location_prefs", Context.MODE_PRIVATE)
        val latitude = prefs.getString("last_latitude", null)
        val longitude = prefs.getString("last_longitude", null)
        val timestamp = prefs.getLong("last_timestamp", 0)
        val history = prefs.getString("location_history", "[]")
        
        return mapOf(
            "latitude" to latitude,
            "longitude" to longitude,
            "timestamp" to timestamp,
            "history" to history
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }
}
