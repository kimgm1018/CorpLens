package kr.corplens.api.modules.system;

import java.time.Instant;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/system")
public class SystemController {

    private final String apiVersion;

    public SystemController(@Value("${corplens.api.version:v1}") String apiVersion) {
        this.apiVersion = apiVersion;
    }

    @GetMapping("/info")
    SystemInfo info() {
        return new SystemInfo("corplens-api", apiVersion, Instant.now());
    }

    record SystemInfo(String service, String apiVersion, Instant serverTime) {
    }
}
