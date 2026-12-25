import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/supabase_config.dart';
import '../controllers/clinic_controller.dart';
import '../data/local_clinic_repository.dart';
import '../data/supabase_clinic_repository.dart';
import '../services/cloud_sync_service.dart';
import '../theme/app_theme.dart';

/// Asistente guiado para conectar Supabase, iniciar sesión, crear/unirse
/// a un consultorio compartido entre odontólogos y migrar datos locales.
class CloudSyncScreen extends StatefulWidget {
  const CloudSyncScreen({
    super.key,
    required this.controller,
  });

  final ClinicController controller;

  @override
  State<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends State<CloudSyncScreen> {
  final _urlCtrl = TextEditingController();
  final _anonKeyCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _doctorNameCtrl = TextEditingController();
  final _clinicNameCtrl = TextEditingController();
  final _inviteCodeCtrl = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _isSignUpMode = false;
  bool _isJoinMode = false;
  String? _statusMessage;
  String? _errorMessage;

  ClinicMembershipInfo? _membership;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _anonKeyCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _doctorNameCtrl.dispose();
    _clinicNameCtrl.dispose();
    _inviteCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final config = await SupabaseConfig.load();
      _urlCtrl.text = config.url;
      _anonKeyCtrl.text = config.anonKey;
      _clinicNameCtrl.text = widget.controller.settings.clinicName;
      _doctorNameCtrl.text = widget.controller.settings.doctorName;

      if (config.isConfigured) {
        final initialized = await SupabaseBootstrap.ensureInitialized(config);
        final client = SupabaseBootstrap.maybeClient;
        if (initialized && client != null && client.auth.currentUser != null) {
          final service = CloudSyncService(client);
          _membership = await service.fetchMyMembership();
        }
      }
    } catch (e) {
      _errorMessage = 'No se pudo cargar el estado de la nube: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveAndConnectProject() async {
    final config = SupabaseConfig(
      url: _urlCtrl.text.trim(),
      anonKey: _anonKeyCtrl.text.trim(),
    );
    if (!config.isConfigured) {
      setState(() {
        _errorMessage =
            'Ingresa una Project URL válida (https://...) y la Anon Public Key.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      await SupabaseConfig.save(config);
      await SupabaseBootstrap.ensureInitialized(config);
      final client = SupabaseBootstrap.maybeClient;
      if (client != null && client.auth.currentUser != null) {
        _membership = await CloudSyncService(client).fetchMyMembership();
      }
      setState(() {
        _statusMessage =
            'Proyecto Supabase conectado. Ahora inicia sesión o crea tu cuenta.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Error al inicializar Supabase: $e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _authenticate() async {
    final client = SupabaseBootstrap.maybeClient;
    if (client == null) {
      setState(() => _errorMessage = 'Primero conecta tu proyecto Supabase.');
      return;
    }
    if (_emailCtrl.text.trim().isEmpty || _passwordCtrl.text.length < 6) {
      setState(() {
        _errorMessage =
            'Ingresa un correo válido y una contraseña de al menos 6 caracteres.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final service = CloudSyncService(client);
      if (_isSignUpMode) {
        await service.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
          displayName: _doctorNameCtrl.text.trim().isEmpty
              ? 'Odontólogo/a'
              : _doctorNameCtrl.text.trim(),
        );
      } else {
        await service.signIn(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }

      if (service.currentUser == null) {
        setState(() {
          _statusMessage =
              'Cuenta creada. Revisa tu correo para confirmar y luego inicia sesión.';
        });
        return;
      }

      final membership = await service.fetchMyMembership();
      if (membership != null) {
        await _activateCloudRepo(client, membership);
      }
      setState(() {
        _membership = membership;
        _statusMessage = membership != null
            ? '¡Sincronización activa con ${membership.clinicName}!'
            : 'Sesión iniciada. Crea un consultorio o únete con un código.';
      });
    } catch (e) {
      setState(() => _errorMessage = 'Error de autenticación: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setupClinic() async {
    final client = SupabaseBootstrap.maybeClient;
    if (client == null) return;
    final doctorName = _doctorNameCtrl.text.trim().isEmpty
        ? 'Dra. Titular'
        : _doctorNameCtrl.text.trim();

    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final service = CloudSyncService(client);
      ClinicMembershipInfo info;
      if (_isJoinMode) {
        if (_inviteCodeCtrl.text.trim().isEmpty) {
          setState(() {
            _errorMessage = 'Ingresa el código de invitación del consultorio.';
          });
          return;
        }
        info = await service.joinSharedClinic(
          inviteCode: _inviteCodeCtrl.text.trim(),
          doctorName: doctorName,
        );
      } else {
        final clinicName = _clinicNameCtrl.text.trim().isEmpty
            ? 'Consultorio Odontológico'
            : _clinicNameCtrl.text.trim();
        info = await service.createSharedClinic(
          clinicName: clinicName,
          doctorName: doctorName,
        );
      }

      await _activateCloudRepo(client, info);
      setState(() {
        _membership = info;
        _statusMessage = _isJoinMode
            ? 'Te uniste a ${info.clinicName}. Todos los pacientes están sincronizados.'
            : 'Consultorio creado. Comparte el código ${info.inviteCode} con el otro odontólogo.';
      });
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo configurar el consultorio: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _activateCloudRepo(
    dynamic client,
    ClinicMembershipInfo info,
  ) async {
    final cloudRepo = SupabaseClinicRepository(
      client: client,
      clinicId: info.clinicId,
      currentUserId: client.auth.currentUser?.id as String?,
    );
    await widget.controller.switchRepository(
      cloudRepo,
      currentMemberId: info.memberId,
    );
  }

  Future<void> _migrateLocalData() async {
    final repo = widget.controller.repository;
    final client = SupabaseBootstrap.maybeClient;
    if (repo is! SupabaseClinicRepository || client == null) return;

    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final service = CloudSyncService(client);
      final count = await service.migrateLocalDataToCloud(
        localRepo: LocalClinicRepository(),
        cloudRepo: repo,
        fallbackDoctorId: _membership?.memberId,
        fallbackDoctorName: _membership?.displayName,
      );
      await widget.controller.refreshFromRepository();
      setState(() {
        _statusMessage = count == 0
            ? 'No había datos locales pendientes por subir.'
            : 'Se subieron $count registros locales (con sus capturas) a la nube.';
      });
    } catch (e) {
      setState(() => _errorMessage = 'Error al migrar datos locales: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnectAndSignOut() async {
    setState(() {
      _busy = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final client = SupabaseBootstrap.maybeClient;
      if (client != null) {
        await CloudSyncService(client).signOut();
      }
      await widget.controller.switchRepository(LocalClinicRepository());
      setState(() {
        _membership = null;
        _statusMessage = 'Sesión cerrada. La app volvió al modo local seguro.';
      });
    } catch (e) {
      setState(() => _errorMessage = 'Error al cerrar sesión: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyInviteCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Código $code copiado al portapapeles.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final client = SupabaseBootstrap.maybeClient;
    final hasClient = client != null;
    final isSignedIn = hasClient && client.auth.currentUser != null;
    final isCloudConnected =
        widget.controller.isCloudConnected && _membership != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sincronización en la nube'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    children: [
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.errorBgOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(color: AppTheme.errorTextOf(context)),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_statusMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.successBgOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: TextStyle(color: AppTheme.successTextOf(context)),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (isCloudConnected)
                        _buildConnectedCard(_membership!)
                      else ...[
                        _buildStep1ProjectCard(hasClient),
                        if (hasClient && !isSignedIn) ...[
                          const SizedBox(height: 14),
                          _buildStep2AuthCard(),
                        ],
                        if (isSignedIn && _membership == null) ...[
                          const SizedBox(height: 14),
                          _buildStep3ClinicCard(),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildConnectedCard(ClinicMembershipInfo info) {
    final inviteCode = info.inviteCode.isNotEmpty
        ? info.inviteCode
        : widget.controller.settings.inviteCode;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.tealSoftOf(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_done_rounded,
                    color: AppTheme.tealOf(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sincronizado en tiempo real',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.tealStrongOf(context),
                        ),
                      ),
                      Text(
                        '${info.clinicName} • ${info.displayName}',
                        style: TextStyle(color: AppTheme.textSecondaryOf(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (inviteCode.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderOf(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Código para invitar al otro odontólogo:',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            inviteCode,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: AppTheme.tealStrongOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Copiar código',
                      onPressed: () => _copyInviteCode(inviteCode),
                      icon: const Icon(Icons.copy_rounded),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _migrateLocalData,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Subir mis datos locales a la nube'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerRed,
                side: const BorderSide(color: AppTheme.dangerRed),
              ),
              onPressed: _busy ? null : _disconnectAndSignOut,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Cerrar sesión y volver a modo local'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1ProjectCard(bool isConnected) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isConnected ? Icons.check_circle_rounded : Icons.looks_one_rounded,
                  color: AppTheme.primaryTeal,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Paso 1: Conectar proyecto Supabase',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Usa la URL y la Anon Public Key de tu proyecto gratuito en Supabase. '
              'Consulta la guía supabase/README_SETUP.md para crearlo en 5 minutos.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Project URL',
                hintText: 'https://tu-proyecto.supabase.co',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _anonKeyCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Supabase Anon Public Key',
                prefixIcon: Icon(Icons.key_rounded),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _saveAndConnectProject,
              icon: const Icon(Icons.cloud_sync_rounded),
              label: Text(
                isConnected ? 'Actualizar conexión' : 'Conectar proyecto',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2AuthCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.looks_two_rounded, color: AppTheme.primaryTeal),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Paso 2: Iniciar sesión o crear cuenta',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Iniciar sesión')),
                ButtonSegment(value: true, label: Text('Crear cuenta')),
              ],
              selected: {_isSignUpMode},
              onSelectionChanged: (s) =>
                  setState(() => _isSignUpMode = s.first),
            ),
            const SizedBox(height: 12),
            if (_isSignUpMode) ...[
              TextField(
                controller: _doctorNameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Tu nombre (ej: Dra. Ana Pérez)',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Contraseña (mín. 6 caracteres)',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _authenticate,
              icon: Icon(_isSignUpMode ? Icons.person_add_rounded : Icons.login_rounded),
              label: Text(_isSignUpMode ? 'Registrarme' : 'Entrar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep3ClinicCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.looks_3_rounded, color: AppTheme.primaryTeal),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Paso 3: Consultorio compartido',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Crear consultorio')),
                ButtonSegment(value: true, label: Text('Unirme con código')),
              ],
              selected: {_isJoinMode},
              onSelectionChanged: (s) => setState(() => _isJoinMode = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _doctorNameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Tu nombre visible en la agenda',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 10),
            if (!_isJoinMode)
              TextField(
                controller: _clinicNameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre del consultorio',
                  prefixIcon: Icon(Icons.local_hospital_outlined),
                ),
              )
            else
              TextField(
                controller: _inviteCodeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Código de invitación (ej: DENT-4K9M)',
                  prefixIcon: Icon(Icons.group_add_outlined),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _setupClinic,
              icon: Icon(
                _isJoinMode ? Icons.group_add_rounded : Icons.add_business_rounded,
              ),
              label: Text(
                _isJoinMode
                    ? 'Unirme al consultorio'
                    : 'Crear consultorio compartido',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
