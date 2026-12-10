import http from 'k6/http';
import { check } from 'k6';

const BASE_URL = __ENV.BASE_URL;

export const options = {
    scenarios: {
        loan_test: {
            executor: 'ramping-arrival-rate',
            startRate: 5,
            timeUnit: '1s',
            preAllocatedVUs: 30,
            maxVUs: 100,

            stages: [
                { duration: '30s', target: 10 },
                { duration: '1m', target: 50 },
                { duration: '3m', target: 50 },
                { duration: '30s', target: 0 },
            ],
        },
    },

    thresholds: {
        http_req_failed: ['rate<0.01'],
        http_req_duration: ['p(95)<300'],
        checks: ['rate>=0.99'],
        dropped_iterations: ['count==0'],
    },
};

export default function () {
    const response = http.post(
        `${BASE_URL}/api/loan/simulate`,
        JSON.stringify({
            amount: 200000,
            annual_rate: 5,
            months: 360,
        }),
        {
            headers: {
                'Content-Type': 'application/json',
            },
            timeout: '10s',
        }
    );

    check(response, {
        'status is 200': (r) => r.status === 200,
    });
}