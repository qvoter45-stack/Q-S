package com.example.colorbloom;

import net.fabricmc.api.ClientModInitializer;

public class ColorBloomClient implements ClientModInitializer {
    @Override
    public void onInitializeClient() {
        // The bloom is defined as minecraft:end_of_frame in
        // assets/minecraft/post_effect/end_of_frame.json and is always on.
    }
}
