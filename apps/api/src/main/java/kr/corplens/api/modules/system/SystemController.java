package kr.corplens.api.modules.system;

import java.time.Instant;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.ExampleObject;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/system")
@Tag(name = "System")
public class SystemController {

    private final String apiVersion;

    public SystemController(@Value("${corplens.api.version:v1}") String apiVersion) {
        this.apiVersion = apiVersion;
    }

    @GetMapping("/info")
    @Operation(
            summary = "API 서비스 정보 조회",
            description = "서비스 식별자, API 버전, 서버의 현재 시각을 반환합니다. 인증은 필요하지 않습니다.",
            responses = @ApiResponse(
                    responseCode = "200",
                    description = "서비스 정보",
                    content = @Content(
                            mediaType = "application/json",
                            schema = @Schema(implementation = SystemInfo.class),
                            examples = @ExampleObject(value = """
                                    {
                                      "service": "corplens-api",
                                      "apiVersion": "v1",
                                      "serverTime": "2026-12-17T10:30:00Z"
                                    }
                                    """))))
    SystemInfo info() {
        return new SystemInfo("corplens-api", apiVersion, Instant.now());
    }

    record SystemInfo(String service, String apiVersion, Instant serverTime) {
    }
}
