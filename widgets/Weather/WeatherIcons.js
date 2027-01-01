const files = {
    sunnyDay: "sunny-day", clearNight: "clear-night",
    cloudyDay: "cloudy-day", cloudyNight: "cloudy-night",
    foggyDay: "foggy", foggyNight: "foggy",
    drizzleDay: "drizzle", drizzleNight: "drizzle",
    rainyDay: "rainy-day", rainyNight: "rainy-night",
    snowyDay: "snowy", snowyNight: "snowy",
    thunderstormDay: "thunderstorm", thunderstormNight: "thunderstorm"
}

function picture(condition) {
    return Qt.resolvedUrl("../BrutClock/icons/" + (files[condition] ?? "sunny-day") + ".svg")
}
