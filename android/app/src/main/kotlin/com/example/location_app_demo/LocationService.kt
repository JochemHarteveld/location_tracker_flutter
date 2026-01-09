package com.example.location_app_demo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import com.google.android.gms.location.*
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*

class LocationService : Service() {
    private var fusedLocationClient: FusedLocationProviderClient? = null
    private var locationCallback: LocationCallback? = null
    private var notificationManager: NotificationManager? = null
    private var sharedPreferences: SharedPreferences? = null
    private var lastUpdateTime: Long = 0

    companion object {
        private const val CHANNEL_ID = "location_tracking_native"
        private const val NOTIFICATION_ID = 2
        private const val TAG = "LocationService"
        private const val UPDATE_INTERVAL = 10000L // 10 seconds
        private const val PREFS_NAME = "location_prefs"
        private const val KEY_LATITUDE = "last_latitude"
        private const val KEY_LONGITUDE = "last_longitude"
        private const val KEY_TIMESTAMP = "last_timestamp"
        private const val KEY_HISTORY = "location_history"
    }

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "LocationService onCreate")
        
        sharedPreferences = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fusedLocationClient = LocationServices.getFusedLocationProviderClient(this)
        
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, createNotification("Initializing...", "Starting location tracking"))
        startLocationUpdates()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Location Tracking",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Continuous location tracking notifications"
                setShowBadge(false)
                enableVibration(false)
                setSound(null, null)
            }
            notificationManager?.createNotificationChannel(channel)
        }
    }

    private fun createNotification(title: String, content: String): android.app.Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(content)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun startLocationUpdates() {
        val locationRequest = LocationRequest.Builder(
            Priority.PRIORITY_HIGH_ACCURACY,
            UPDATE_INTERVAL
        ).apply {
            setMinUpdateIntervalMillis(UPDATE_INTERVAL)
            setWaitForAccurateLocation(false)
        }.build()

        locationCallback = object : LocationCallback() {
            override fun onLocationResult(locationResult: LocationResult) {
                val location = locationResult.lastLocation
                if (location != null) {
                    val currentTime = System.currentTimeMillis()
                    
                    // Throttle updates to once every 10 seconds
                    if (currentTime - lastUpdateTime >= UPDATE_INTERVAL) {
                        lastUpdateTime = currentTime
                        handleLocationUpdate(location.latitude, location.longitude)
                    }
                }
            }
        }

        try {
            fusedLocationClient?.requestLocationUpdates(
                locationRequest,
                locationCallback!!,
                mainLooper
            )
            Log.d(TAG, "Location updates started")
        } catch (e: SecurityException) {
            Log.e(TAG, "Permission denied: ${e.message}")
        }
    }

    private fun handleLocationUpdate(latitude: Double, longitude: Double) {
        Log.d(TAG, "Location update: Lat=$latitude, Lon=$longitude")
        
        // Save to SharedPreferences
        saveLocation(latitude, longitude)
        
        // Update notification
        val latStr = String.format("%.6f", latitude)
        val lonStr = String.format("%.6f", longitude)
        val notification = createNotification(
            "Location Tracking",
            "Lat: $latStr, Lon: $lonStr"
        )
        notificationManager?.notify(NOTIFICATION_ID, notification)
    }

    private fun saveLocation(latitude: Double, longitude: Double) {
        val timestamp = System.currentTimeMillis()
        val editor = sharedPreferences?.edit()
        
        // Save latest location
        editor?.putString(KEY_LATITUDE, latitude.toString())
        editor?.putString(KEY_LONGITUDE, longitude.toString())
        editor?.putLong(KEY_TIMESTAMP, timestamp)
        
        // Add to history
        val history = loadHistory()
        val newEntry = JSONObject().apply {
            put("latitude", latitude)
            put("longitude", longitude)
            put("timestamp", timestamp)
        }
        
        history.put(0, newEntry)
        
        // Keep only last 50 entries
        while (history.length() > 50) {
            history.remove(history.length() - 1)
        }
        
        editor?.putString(KEY_HISTORY, history.toString())
        editor?.apply()
        
        Log.d(TAG, "Location saved to SharedPreferences")
    }

    private fun loadHistory(): JSONArray {
        val historyString = sharedPreferences?.getString(KEY_HISTORY, null)
        return if (historyString != null) {
            try {
                JSONArray(historyString)
            } catch (e: Exception) {
                JSONArray()
            }
        } else {
            JSONArray()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "onStartCommand")
        return START_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        Log.d(TAG, "LocationService onDestroy")
        locationCallback?.let {
            fusedLocationClient?.removeLocationUpdates(it)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
