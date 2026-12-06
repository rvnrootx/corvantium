pragma Singleton

import QtQuick
import Quickshell

Scope {
    id: fmt

    function pad(value) {
        return value < 10 ? "0" + value : String(value);
    }

    function clock(date, format) {
        return Qt.formatTime(date, format || Theme.clockFormat);
    }

    function longDate(date) {
        return Qt.formatDate(date, "dddd, d MMMM");
    }

    function shortDate(date) {
        return Qt.formatDate(date, "ddd d MMM");
    }

    function duration(seconds) {
        const total = Math.max(0, Math.floor(seconds || 0));
        const hours = Math.floor(total / 3600);
        if (hours > 0)
            return hours + ":" + pad(Math.floor((total % 3600) / 60)) + ":" + pad(total % 60);
        return Math.floor(total / 60) + ":" + pad(total % 60);
    }

    function minutes(seconds) {
        const total = Math.max(0, Math.floor(seconds || 0));
        if (total >= 3600) {
            const hours = Math.floor(total / 3600);
            const rest = Math.floor((total % 3600) / 60);
            return hours + " h" + (rest > 0 ? " " + rest + " m" : "");
        }
        return total + " min";
    }

    function bytesPerSecond(value) {
        const rate = Math.max(0, value || 0);
        if (rate < 1000) return Math.round(rate) + " B/s";
        if (rate < 1000000) return (rate / 1000).toFixed(1) + " KB/s";
        if (rate < 1000000000) return (rate / 1000000).toFixed(1) + " MB/s";
        return (rate / 1000000000).toFixed(1) + " GB/s";
    }

    function bytes(value) {
        const size = Math.max(0, value || 0);
        if (size < 1024) return Math.round(size) + " B";
        if (size < 1048576) return (size / 1024).toFixed(0) + " KB";
        if (size < 1073741824) return (size / 1048576).toFixed(1) + " MB";
        return (size / 1073741824).toFixed(2) + " GB";
    }

    function percent(value) {
        return Math.round(Math.max(0, Math.min(1, value || 0)) * 100);
    }

    function relative(timestamp) {
        const delta = Math.max(0, (Date.now() - timestamp) / 1000);
        if (delta < 45) return "just now";
        if (delta < 3600) return Math.round(delta / 60) + " min ago";
        if (delta < 86400) return Math.round(delta / 3600) + " h ago";
        return Math.round(delta / 86400) + " d ago";
    }

    function greeting(date) {
        const hour = (date || new Date()).getHours();
        if (hour < 5) return "Still awake";
        if (hour < 12) return "Good morning";
        if (hour < 18) return "Good afternoon";
        return "Good evening";
    }
}
