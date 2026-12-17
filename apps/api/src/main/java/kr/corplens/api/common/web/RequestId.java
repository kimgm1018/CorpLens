package kr.corplens.api.common.web;

import jakarta.servlet.http.HttpServletRequest;

public final class RequestId {

    public static final String ATTRIBUTE = RequestId.class.getName() + ".requestId";
    public static final String MDC_KEY = "requestId";

    private RequestId() {
    }

    public static String from(HttpServletRequest request) {
        Object value = request.getAttribute(ATTRIBUTE);
        return value instanceof String requestId ? requestId : "unknown";
    }
}
