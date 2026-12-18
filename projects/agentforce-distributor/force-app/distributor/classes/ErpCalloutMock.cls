/**
 * HttpCalloutMock for the mock ERP (TST-12): answers by path with a status and a body, records every request,
 * and can throw a CalloutException as a timeout would.
 */
@IsTest
public class ErpCalloutMock implements HttpCalloutMock {
    private final Map<String, HttpResponse> responsesByPath = new Map<String, HttpResponse>();
    private Boolean throwOnSend = false;
    public final List<HttpRequest> requests = new List<HttpRequest>();

    /** Answers GET /partners/{code}/credit with 200 and the figures given. */
    public ErpCalloutMock credit(String partnerCode, Decimal creditLimit, Decimal openBalance, Boolean blocked) {
        Map<String, Object> body = new Map<String, Object>{
            'partnerCode' => partnerCode,
            'currency' => 'EUR',
            'creditLimit' => creditLimit,
            'openBalance' => openBalance,
            'availableCredit' => creditLimit - openBalance,
            'blocked' => blocked
        };
        return answer('/partners/' + partnerCode + '/credit', 200, JSON.serialize(body));
    }

    /** Answers a path with any status and body. */
    public ErpCalloutMock answer(String path, Integer status, String body) {
        HttpResponse response = new HttpResponse();
        response.setStatusCode(status);
        response.setHeader('content-type', 'application/json');
        response.setBody(body);
        responsesByPath.put(path, response);
        return this;
    }

    public ErpCalloutMock throwing() {
        throwOnSend = true;
        return this;
    }

    public HttpResponse respond(HttpRequest request) {
        requests.add(request);
        if (throwOnSend) {
            throw new CalloutException('Read timed out');
        }
        String path = request.getEndpoint().removeStart(ErpClient.NAMED_CREDENTIAL);
        HttpResponse response = responsesByPath.get(path);
        if (response == null) {
            response = new HttpResponse();
            response.setStatusCode(404);
            response.setBody('{"error":{"code":"NOT_FOUND","message":"No such resource."}}');
        }
        return response;
    }
}
