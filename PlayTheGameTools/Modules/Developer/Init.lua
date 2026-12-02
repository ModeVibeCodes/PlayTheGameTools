local _, addon = ...

-- An explicit lifecycle demonstration, with no gameplay behavior or events.
addon:RegisterModule("foundation", {
    title = "Developer Mode",
    developer = true,
    description = "Module registry and saved settings diagnostics. The registry toggle is a lifecycle check.",
    defaultEnabled = true,
    OnInitialize = function(self)
        self.status = "Disabled"
    end,
    OnEnable = function(self)
        self.status = "Enabled"
    end,
    OnDisable = function(self)
        self.status = "Disabled"
    end,
})
