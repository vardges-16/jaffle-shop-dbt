{% docs customer_type %}
How a customer is classified by their order history:

| value      | meaning                         |
|------------|---------------------------------|
| prospect   | Signed up, never ordered        |
| new        | Exactly one order               |
| returning  | Two or more orders              |
{% enddocs %}

{% docs order_margin %}
Order subtotal minus the summed supply cost of every item. Excludes tax.
{% enddocs %}