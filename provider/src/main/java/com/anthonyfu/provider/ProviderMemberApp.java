package com.anthonyfu.provider;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.domain.EntityScan;

@SpringBootApplication
@EntityScan("com.anthonyfu.entity")
public class ProviderMemberApp {
    public static void main(String[] args) {
        SpringApplication.run(ProviderMemberApp.class, args);
    }
}
