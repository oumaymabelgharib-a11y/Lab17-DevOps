package com.example.user;

import java.util.List;
import java.util.Map;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

@SpringBootApplication
@RestController
public class UserApplication {
    public static void main(String[] args) {
        SpringApplication.run(UserApplication.class, args);
    }

    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "UP");
    }

    @GetMapping("/users")
    public List<Map<String, Object>> users(@RequestParam(defaultValue = "false") boolean simulateError) {
        String version = System.getenv().getOrDefault("APP_VERSION", "1.0");
        if (simulateError && "1.1".equals(version)) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Lab regression");
        }
        return List.of(Map.of("id", 1, "name", "Lina", "version", version));
    }
}
