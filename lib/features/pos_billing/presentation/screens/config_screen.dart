import 'package:flutter/material.dart';

import '../../../../main.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/exchange_rate_service.dart';
import '../../domain/entities/store_config.dart';

class ConfigScreen extends StatefulWidget {
  const ConfigScreen({super.key});

  @override
  State<ConfigScreen> createState() => _ConfigScreenState();
}

class _ConfigScreenState extends State<ConfigScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _rifController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _rateController;
  late TextEditingController _vatController;

  bool _loadingBCV = false;
  bool _loadingBinance = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final config = AppStateProvider.of(context).config;
    _nameController = TextEditingController(text: config.storeName);
    _rifController = TextEditingController(text: config.rif);
    _phoneController = TextEditingController(text: config.phone);
    _addressController = TextEditingController(text: config.address);
    _rateController = TextEditingController(text: config.exchangeRateVES.toString());
    _vatController = TextEditingController(text: config.defaultVatPercentage.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rifController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _rateController.dispose();
    _vatController.dispose();
    super.dispose();
  }

  void _save(AppState state) {
    if (!_formKey.currentState!.validate()) return;

    final rate = double.tryParse(_rateController.text) ?? state.config.exchangeRateVES;
    final vat = double.tryParse(_vatController.text) ?? state.config.defaultVatPercentage;

    final newConfig = StoreConfig(
      storeName: _nameController.text.trim(),
      rif: _rifController.text.trim().toUpperCase(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      exchangeRateVES: rate,
      defaultVatPercentage: vat,
    );

    state.updateConfig(newConfig);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Configuración del comercio guardada con éxito'),
        backgroundColor: AppTheme.accentGreen,
      ),
    );
  }

  Future<void> _getBCVRate() async {
    setState(() => _loadingBCV = true);
    try {
      final rate = await ExchangeRateService.fetchBCVRate();
      if (!mounted) return;
      _rateController.text = rate.toStringAsFixed(2);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tasa BCV cargada con éxito: ${rate.toStringAsFixed(2)} Bs/\$'),
          backgroundColor: AppTheme.accentGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al obtener tasa BCV: $e'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingBCV = false);
    }
  }

  Future<void> _getBinanceRate() async {
    setState(() => _loadingBinance = true);
    try {
      final rate = await ExchangeRateService.fetchUSDTBinanceRate();
      if (!mounted) return;
      _rateController.text = rate.toStringAsFixed(2);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tasa USDT Binance P2P cargada con éxito: ${rate.toStringAsFixed(2)} Bs/\$'),
          backgroundColor: AppTheme.accentGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al obtener tasa Binance P2P: $e'),
          backgroundColor: AppTheme.accentRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingBinance = false);
    }
  }

  Widget buildRateHelperButtons() {
    return Row(
      children: [
        TextButton.icon(
          onPressed: _loadingBCV ? null : _getBCVRate,
          icon: _loadingBCV
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.accentAmber),
                  ),
                )
              : const Icon(Icons.account_balance, size: 16, color: AppTheme.accentAmber),
          label: const Text(
            'Cargar BCV',
            style: TextStyle(fontSize: 12, color: AppTheme.accentAmber),
          ),
        ),
        const SizedBox(width: 8),
        TextButton.icon(
          onPressed: _loadingBinance ? null : _getBinanceRate,
          icon: _loadingBinance
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryBlue),
                  ),
                )
              : const Icon(Icons.swap_horizontal_circle, size: 16, color: AppTheme.primaryBlue),
          label: const Text(
            'Cargar Binance P2P',
            style: TextStyle(fontSize: 12, color: AppTheme.primaryBlue),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header card
              Card(
                child: Padding(
                  padding: EdgeInsets.all(MediaQuery.of(context).size.width < 700 ? 14 : 20),
                  child: Row(
                    children: [
                      Icon(Icons.settings, color: AppTheme.primaryBlue, size: MediaQuery.of(context).size.width < 700 ? 28 : 36),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Configuración General de la Tienda',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Actualiza los datos del comercio, tasa oficial e IVA.',
                              style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Inputs Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 650;
                  return Column(
                    children: [
                      if (isWide) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Nombre Legal del Comercio',
                                  prefixIcon: Icon(Icons.store),
                                ),
                                validator: (val) => val == null || val.isEmpty
                                    ? 'Campo obligatorio'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _rifController,
                                decoration: const InputDecoration(
                                  labelText: 'RIF (Registro de Información Fiscal)',
                                  prefixIcon: Icon(Icons.badge),
                                  hintText: 'J-12345678-9',
                                ),
                                validator: (val) => val == null || val.isEmpty
                                    ? 'Campo obligatorio'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _phoneController,
                                decoration: const InputDecoration(
                                  labelText: 'Teléfono de Contacto',
                                  prefixIcon: Icon(Icons.phone),
                                ),
                                validator: (val) => val == null || val.isEmpty
                                    ? 'Campo obligatorio'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    controller: _rateController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(
                                      labelText: 'Tasa de Cambio VES per USD (Bs/\$)',
                                      prefixIcon: Icon(Icons.monetization_on),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.isEmpty) return 'Campo obligatorio';
                                      final numVal = double.tryParse(val);
                                      if (numVal == null || numVal <= 0) return 'Tasa inválida';
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 4),
                                  buildRateHelperButtons(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Nombre Legal del Comercio',
                            prefixIcon: Icon(Icons.store),
                          ),
                          validator: (val) =>
                              val == null || val.isEmpty ? 'Campo obligatorio' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _rifController,
                          decoration: const InputDecoration(
                            labelText: 'RIF',
                            prefixIcon: Icon(Icons.badge),
                          ),
                          validator: (val) =>
                              val == null || val.isEmpty ? 'Campo obligatorio' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono de Contacto',
                            prefixIcon: Icon(Icons.phone),
                          ),
                          validator: (val) =>
                              val == null || val.isEmpty ? 'Campo obligatorio' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _rateController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Tasa de Cambio VES/USD (Bs/\$)',
                            prefixIcon: Icon(Icons.monetization_on),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) return 'Campo obligatorio';
                            final numVal = double.tryParse(val);
                            if (numVal == null || numVal <= 0) return 'Tasa inválida';
                            return null;
                          },
                        ),
                        const SizedBox(height: 4),
                        buildRateHelperButtons(),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: isWide ? 1 : 2,
                            child: TextFormField(
                              controller: _vatController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Alícuota IVA General (%)',
                                prefixIcon: Icon(Icons.receipt),
                              ),
                              validator: (val) {
                                if (val == null || val.isEmpty) return 'Campo obligatorio';
                                final numVal = double.tryParse(val);
                                if (numVal == null || numVal < 0) return 'Impuesto inválida';
                                return null;
                              },
                            ),
                          ),
                          if (isWide) const Expanded(child: SizedBox()),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _addressController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Dirección Comercial del Establecimiento',
                          prefixIcon: Icon(Icons.location_on),
                        ),
                        validator: (val) =>
                            val == null || val.isEmpty ? 'Campo obligatorio' : null,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),

              // Save button
              SizedBox(
                width: 220,
                child: ElevatedButton.icon(
                  onPressed: () => _save(state),
                  icon: const Icon(Icons.save),
                  label: const Text('GUARDAR CONFIGURACIÓN'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
