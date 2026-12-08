package com.example.colorbloom;

import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.minecraft.resources.Identifier;

public class ColorBloomClient implements ClientModInitializer {
    public static final String MOD_ID = "colorbloom";
    public static final Identifier BLOOM = Identifier.fromNamespaceAndPath(MOD_ID, "bloom");

    @Override
    public void onInitializeClient() {
        // Keep the bloom post-effect active while a world is loaded.
        ClientTickEvents.END_CLIENT_TICK.register(mc -> {
            if (mc.level != null) {
                mc.gameRenderer.setPostEffect(BLOOM);
            }
        });
    }
}
