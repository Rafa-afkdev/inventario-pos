class StoreConfig {
  final double exchangeRateVES;
  final double exchangeRateUSDT;
  final double defaultVatPercentage;
  final String storeName;
  final String rif;
  final String phone;
  final String address;

  StoreConfig({
    required this.exchangeRateVES,
    this.exchangeRateUSDT = 0.0,
    required this.defaultVatPercentage,
    required this.storeName,
    required this.rif,
    required this.phone,
    required this.address,
  });

  factory StoreConfig.fromJson(Map<String, dynamic> json) {
    final bcv = (json['exchangeRateVES'] as num).toDouble();
    final usdt = json['exchangeRateUSDT'] != null
        ? (json['exchangeRateUSDT'] as num).toDouble()
        : (bcv * 1.18);
    return StoreConfig(
      exchangeRateVES: bcv,
      exchangeRateUSDT: usdt > 0 ? usdt : (bcv * 1.18),
      defaultVatPercentage: (json['defaultVatPercentage'] as num).toDouble(),
      storeName: json['storeName'] as String,
      rif: json['rif'] as String,
      phone: json['phone'] as String,
      address: json['address'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'exchangeRateVES': exchangeRateVES,
      'exchangeRateUSDT': exchangeRateUSDT,
      'defaultVatPercentage': defaultVatPercentage,
      'storeName': storeName,
      'rif': rif,
      'phone': phone,
      'address': address,
    };
  }

  StoreConfig copyWith({
    double? exchangeRateVES,
    double? exchangeRateUSDT,
    double? defaultVatPercentage,
    String? storeName,
    String? rif,
    String? phone,
    String? address,
  }) {
    return StoreConfig(
      exchangeRateVES: exchangeRateVES ?? this.exchangeRateVES,
      exchangeRateUSDT: exchangeRateUSDT ?? this.exchangeRateUSDT,
      defaultVatPercentage: defaultVatPercentage ?? this.defaultVatPercentage,
      storeName: storeName ?? this.storeName,
      rif: rif ?? this.rif,
      phone: phone ?? this.phone,
      address: address ?? this.address,
    );
  }
}
