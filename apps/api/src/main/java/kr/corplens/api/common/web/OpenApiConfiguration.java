package kr.corplens.api.common.web;

import io.swagger.v3.oas.annotations.OpenAPIDefinition;
import io.swagger.v3.oas.annotations.info.Contact;
import io.swagger.v3.oas.annotations.info.Info;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.context.annotation.Configuration;

@Configuration
@OpenAPIDefinition(
        info = @Info(
                title = "CorpLens API",
                version = "v1",
                description = "기업 정보 수집과 근거 기반 재무 분석을 위한 CorpLens 내부 API. "
                        + "Swagger에는 현재 애플리케이션에 구현된 엔드포인트만 표시됩니다.",
                contact = @Contact(name = "CorpLens")),
        tags = {
                @Tag(name = "System", description = "서비스 및 API 실행 상태"),
                @Tag(name = "Companies", description = "기업 및 공시 데이터 조회·수집"),
                @Tag(name = "Authentication", description = "세션 기반 가입 및 인증"),
                @Tag(name = "Analysis", description = "재무 지표와 분석 결과")
        })
public class OpenApiConfiguration {
}
