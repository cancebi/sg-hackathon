import math


def simulate_loan(amount: float, annual_rate: float, months: int):
    monthly_rate = annual_rate / 100 / 12

    if monthly_rate == 0:
        payment = amount / months
    else:
        payment = (
            amount * monthly_rate
            / -math.expm1(-months * math.log1p(monthly_rate))
        )

    balance = amount
    schedule = []

    for month in range(1, months + 1):
        interest = balance * monthly_rate
        principal = payment - interest
        balance -= principal

        schedule.append({
            "month": month,
            "payment": round(payment, 2),
            "interest": round(interest, 2),
            "principal": round(principal, 2),
            "balance": round(max(balance, 0), 2)
        })

    return {
        "monthly_payment": round(payment, 2),
        "total_payment": round(payment * months, 2),
        "total_interest": round(payment * months - amount, 2),
        "schedule": schedule
    }