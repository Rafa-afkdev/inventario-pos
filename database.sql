-- WARNING: This schema is for context only and is not meant to be run.
-- Table order and constraints may not be valid for execution.

CREATE TABLE public.todos (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  name text NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT timezone('utc'::text, now()),
  CONSTRAINT todos_pkey PRIMARY KEY (id)
);
CREATE TABLE public.profiles (
  id uuid NOT NULL,
  nombre_completo character varying NOT NULL,
  rol USER-DEFINED NOT NULL DEFAULT 'vendedor'::rol_usuario_enum,
  telefono character varying,
  activo boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id)
);
CREATE TABLE public.cotizaciones (
  id_cotizacion bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  precio numeric NOT NULL,
  precio_anterior numeric DEFAULT NULL::numeric,
  precio_usdt numeric DEFAULT NULL::numeric,
  precio_usdt_anterior numeric DEFAULT NULL::numeric,
  fecha date NOT NULL DEFAULT CURRENT_DATE,
  hora time without time zone NOT NULL DEFAULT CURRENT_TIME,
  usuario_registro uuid,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT cotizaciones_pkey PRIMARY KEY (id_cotizacion),
  CONSTRAINT cotizaciones_usuario_registro_fkey FOREIGN KEY (usuario_registro) REFERENCES public.profiles(id)
);
CREATE TABLE public.categorias (
  id_categoria bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL UNIQUE,
  descripcion text,
  activo boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT categorias_pkey PRIMARY KEY (id_categoria)
);
CREATE TABLE public.productos (
  id_producto bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  sku character varying UNIQUE,
  codigo_barra character varying UNIQUE,
  codigo_fabricante character varying,
  nombre character varying NOT NULL,
  descripcion text,
  id_categoria bigint,
  tipo_producto USER-DEFINED NOT NULL DEFAULT 'repuesto'::tipo_producto_enum,
  unidad_medida character varying NOT NULL DEFAULT 'UND'::character varying,
  stock integer NOT NULL DEFAULT 0,
  stock_minimo integer DEFAULT 2,
  stock_maximo integer,
  ubicacion_estante character varying,
  es_serializable boolean DEFAULT false,
  meses_garantia integer DEFAULT 0,
  precio_costo_usd numeric DEFAULT 0.0000,
  precio_costo_bs numeric DEFAULT 0.00,
  precio_venta_usd numeric NOT NULL DEFAULT 0.0000,
  precio_venta_bs numeric NOT NULL DEFAULT 0.00,
  especificaciones jsonb DEFAULT '{}'::jsonb,
  activo boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT productos_pkey PRIMARY KEY (id_producto),
  CONSTRAINT productos_id_categoria_fkey FOREIGN KEY (id_categoria) REFERENCES public.categorias(id_categoria)
);
CREATE TABLE public.producto_seriales (
  id_serial bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_producto bigint NOT NULL,
  numero_serial character varying NOT NULL UNIQUE,
  estado USER-DEFINED NOT NULL DEFAULT 'en_stock'::estado_serial_enum,
  id_compra bigint,
  id_venta bigint,
  fecha_venta timestamp with time zone,
  fecha_vencimiento_garantia date,
  notas text,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT producto_seriales_pkey PRIMARY KEY (id_serial),
  CONSTRAINT producto_seriales_id_producto_fkey FOREIGN KEY (id_producto) REFERENCES public.productos(id_producto)
);
CREATE TABLE public.movimientos_inventario (
  id_movimiento bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_producto bigint NOT NULL,
  tipo_movimiento USER-DEFINED NOT NULL,
  cantidad integer NOT NULL,
  stock_anterior integer NOT NULL,
  stock_nuevo integer NOT NULL,
  id_referencia_origen bigint,
  motivo character varying,
  id_usuario uuid,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT movimientos_inventario_pkey PRIMARY KEY (id_movimiento),
  CONSTRAINT movimientos_inventario_id_producto_fkey FOREIGN KEY (id_producto) REFERENCES public.productos(id_producto),
  CONSTRAINT movimientos_inventario_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.profiles(id)
);
CREATE TABLE public.clientes (
  id_cliente bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  cedula_rif character varying NOT NULL UNIQUE,
  nombre character varying NOT NULL,
  apellido character varying DEFAULT NULL::character varying,
  telefono character varying DEFAULT NULL::character varying,
  correo character varying DEFAULT NULL::character varying,
  direccion text,
  es_juridico boolean DEFAULT false,
  limite_credito_usd numeric DEFAULT 0.00,
  saldo_pendiente_usd numeric DEFAULT 0.00,
  activo boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT clientes_pkey PRIMARY KEY (id_cliente)
);
CREATE TABLE public.proveedores (
  id_proveedor character varying NOT NULL,
  rif character varying NOT NULL UNIQUE,
  nombre character varying NOT NULL,
  contacto_representante character varying,
  telefono character varying,
  correo character varying,
  direccion text,
  activo boolean DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT proveedores_pkey PRIMARY KEY (id_proveedor)
);
CREATE TABLE public.caja (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  monto_inicial_bs numeric NOT NULL DEFAULT 0.00,
  monto_inicial_usd numeric NOT NULL DEFAULT 0.00,
  monto_inicial_usdt numeric NOT NULL DEFAULT 0.00,
  monto_efectivo_bs numeric NOT NULL DEFAULT 0.00,
  monto_efectivo_usd numeric NOT NULL DEFAULT 0.00,
  monto_efectivo_usdt numeric NOT NULL DEFAULT 0.00,
  monto_final_bs numeric NOT NULL DEFAULT 0.00,
  monto_final_usd numeric NOT NULL DEFAULT 0.00,
  monto_final_usdt numeric NOT NULL DEFAULT 0.00,
  esta_abierta boolean NOT NULL DEFAULT true,
  id_usuario_apertura uuid,
  id_usuario_cierre uuid,
  fecha_apertura timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fecha_cierre timestamp with time zone,
  CONSTRAINT caja_pkey PRIMARY KEY (id),
  CONSTRAINT caja_id_usuario_apertura_fkey FOREIGN KEY (id_usuario_apertura) REFERENCES public.profiles(id),
  CONSTRAINT caja_id_usuario_cierre_fkey FOREIGN KEY (id_usuario_cierre) REFERENCES public.profiles(id)
);
CREATE TABLE public.compras (
  id_compra bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  numero_factura character varying,
  numero_control character varying,
  id_proveedor character varying,
  subtotal_usd numeric NOT NULL DEFAULT 0.0000,
  subtotal_bs numeric NOT NULL DEFAULT 0.00,
  impuestos_usd numeric DEFAULT 0.0000,
  impuestos_bs numeric DEFAULT 0.00,
  total_usd numeric NOT NULL DEFAULT 0.0000,
  total_bs numeric NOT NULL DEFAULT 0.00,
  total_usdt numeric DEFAULT 0.0000,
  tasa_cambio numeric NOT NULL,
  tasa_usdt numeric DEFAULT NULL::numeric,
  estado USER-DEFINED DEFAULT 'recibida'::estado_compra_enum,
  fecha_compra date NOT NULL DEFAULT CURRENT_DATE,
  id_usuario_comprador uuid,
  notas text,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT compras_pkey PRIMARY KEY (id_compra),
  CONSTRAINT compras_id_proveedor_fkey FOREIGN KEY (id_proveedor) REFERENCES public.proveedores(id_proveedor),
  CONSTRAINT compras_id_usuario_comprador_fkey FOREIGN KEY (id_usuario_comprador) REFERENCES public.profiles(id)
);
CREATE TABLE public.detalle_compras (
  id_detalle bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_compra bigint NOT NULL,
  id_producto bigint NOT NULL,
  cantidad integer NOT NULL,
  precio_unitario_usd numeric NOT NULL,
  precio_unitario_bs numeric NOT NULL,
  subtotal_usd numeric NOT NULL,
  subtotal_bs numeric NOT NULL,
  CONSTRAINT detalle_compras_pkey PRIMARY KEY (id_detalle),
  CONSTRAINT detalle_compras_id_compra_fkey FOREIGN KEY (id_compra) REFERENCES public.compras(id_compra),
  CONSTRAINT detalle_compras_id_producto_fkey FOREIGN KEY (id_producto) REFERENCES public.productos(id_producto)
);
CREATE TABLE public.ventas (
  id_venta bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  numero_factura character varying,
  id_caja bigint,
  id_cliente bigint,
  subtotal_usd numeric NOT NULL DEFAULT 0.0000,
  subtotal_bs numeric NOT NULL DEFAULT 0.00,
  descuento_usd numeric DEFAULT 0.0000,
  descuento_bs numeric DEFAULT 0.00,
  total_usd numeric NOT NULL DEFAULT 0.0000,
  total_bs numeric NOT NULL DEFAULT 0.00,
  total_usdt numeric DEFAULT 0.0000,
  tasa_cambio numeric NOT NULL,
  tasa_usdt numeric DEFAULT NULL::numeric,
  estado character varying NOT NULL DEFAULT 'completada'::character varying,
  es_credito boolean DEFAULT false,
  fecha_limite_credito date,
  id_vendedor uuid,
  fecha_venta timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  notas text,
  CONSTRAINT ventas_pkey PRIMARY KEY (id_venta),
  CONSTRAINT ventas_id_caja_fkey FOREIGN KEY (id_caja) REFERENCES public.caja(id),
  CONSTRAINT ventas_id_cliente_fkey FOREIGN KEY (id_cliente) REFERENCES public.clientes(id_cliente),
  CONSTRAINT ventas_id_vendedor_fkey FOREIGN KEY (id_vendedor) REFERENCES public.profiles(id)
);
CREATE TABLE public.detalle_ventas (
  id_detalle bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_venta bigint NOT NULL,
  id_producto bigint NOT NULL,
  id_serial bigint,
  cantidad integer NOT NULL DEFAULT 1,
  precio_unitario_usd numeric NOT NULL,
  precio_unitario_bs numeric NOT NULL,
  subtotal_usd numeric NOT NULL,
  subtotal_bs numeric NOT NULL,
  descuento_usd numeric DEFAULT 0.0000,
  descuento_bs numeric DEFAULT 0.00,
  total_usd numeric NOT NULL,
  total_bs numeric NOT NULL,
  porcentaje_descuento numeric DEFAULT 0.00,
  CONSTRAINT detalle_ventas_pkey PRIMARY KEY (id_detalle),
  CONSTRAINT detalle_ventas_id_venta_fkey FOREIGN KEY (id_venta) REFERENCES public.ventas(id_venta),
  CONSTRAINT detalle_ventas_id_producto_fkey FOREIGN KEY (id_producto) REFERENCES public.productos(id_producto),
  CONSTRAINT detalle_ventas_id_serial_fkey FOREIGN KEY (id_serial) REFERENCES public.producto_seriales(id_serial)
);
CREATE TABLE public.pagos_ventas (
  id_pago bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_venta bigint NOT NULL,
  metodo_pago USER-DEFINED NOT NULL,
  monto_moneda_original numeric NOT NULL,
  monto_equivalente_usd numeric NOT NULL,
  tasa_aplicada numeric NOT NULL,
  referencia character varying,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pagos_ventas_pkey PRIMARY KEY (id_pago),
  CONSTRAINT pagos_ventas_id_venta_fkey FOREIGN KEY (id_venta) REFERENCES public.ventas(id_venta)
);
CREATE TABLE public.devoluciones (
  id_devolucion bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_venta bigint,
  motivo text NOT NULL,
  total_reembolso_usd numeric DEFAULT 0.0000,
  total_reembolso_bs numeric DEFAULT 0.00,
  fecha_devolucion timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_usuario uuid,
  CONSTRAINT devoluciones_pkey PRIMARY KEY (id_devolucion),
  CONSTRAINT devoluciones_id_venta_fkey FOREIGN KEY (id_venta) REFERENCES public.ventas(id_venta),
  CONSTRAINT devoluciones_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.profiles(id)
);
CREATE TABLE public.detalle_devoluciones (
  id_detalle_devolucion bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_devolucion bigint NOT NULL,
  id_producto bigint NOT NULL,
  id_serial bigint,
  cantidad_devuelta integer NOT NULL,
  precio_unitario_usd numeric NOT NULL,
  precio_unitario_bs numeric NOT NULL,
  total_usd numeric NOT NULL,
  total_bs numeric NOT NULL,
  CONSTRAINT detalle_devoluciones_pkey PRIMARY KEY (id_detalle_devolucion),
  CONSTRAINT detalle_devoluciones_id_devolucion_fkey FOREIGN KEY (id_devolucion) REFERENCES public.devoluciones(id_devolucion),
  CONSTRAINT detalle_devoluciones_id_producto_fkey FOREIGN KEY (id_producto) REFERENCES public.productos(id_producto),
  CONSTRAINT detalle_devoluciones_id_serial_fkey FOREIGN KEY (id_serial) REFERENCES public.producto_seriales(id_serial)
);
CREATE TABLE public.usuarios (
  id_usuario bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  username character varying NOT NULL UNIQUE,
  email character varying NOT NULL UNIQUE,
  password_hash character varying NOT NULL,
  nombre_completo character varying NOT NULL,
  rol USER-DEFINED NOT NULL DEFAULT 'vendedor'::rol_usuario_enum,
  telefono character varying,
  activo boolean DEFAULT true,
  ultimo_login timestamp with time zone,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT usuarios_pkey PRIMARY KEY (id_usuario)
);

-- ============================================================================
-- POLÍTICAS RLS (Row Level Security) / PERMISOS COMPLETOS EN SUPABASE
-- ============================================================================

-- CLIENTES
ALTER TABLE public.clientes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en clientes" ON public.clientes;
CREATE POLICY "Permitir todo en clientes" ON public.clientes FOR ALL USING (true) WITH CHECK (true);

-- PROVEEDORES
ALTER TABLE public.proveedores ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en proveedores" ON public.proveedores;
CREATE POLICY "Permitir todo en proveedores" ON public.proveedores FOR ALL USING (true) WITH CHECK (true);

-- PRODUCTOS
ALTER TABLE public.productos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en productos" ON public.productos;
CREATE POLICY "Permitir todo en productos" ON public.productos FOR ALL USING (true) WITH CHECK (true);

-- CATEGORIAS
ALTER TABLE public.categorias ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en categorias" ON public.categorias;
CREATE POLICY "Permitir todo en categorias" ON public.categorias FOR ALL USING (true) WITH CHECK (true);

-- VENTAS
ALTER TABLE public.ventas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en ventas" ON public.ventas;
CREATE POLICY "Permitir todo en ventas" ON public.ventas FOR ALL USING (true) WITH CHECK (true);

-- DETALLE VENTAS
ALTER TABLE public.detalle_ventas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en detalle_ventas" ON public.detalle_ventas;
CREATE POLICY "Permitir todo en detalle_ventas" ON public.detalle_ventas FOR ALL USING (true) WITH CHECK (true);

-- PAGOS VENTAS
ALTER TABLE public.pagos_ventas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pagos_ventas ALTER COLUMN metodo_pago TYPE character varying USING metodo_pago::character varying;
DROP POLICY IF EXISTS "Permitir todo en pagos_ventas" ON public.pagos_ventas;
CREATE POLICY "Permitir todo en pagos_ventas" ON public.pagos_ventas FOR ALL USING (true) WITH CHECK (true);

-- MOVIMIENTOS INVENTARIO
ALTER TABLE public.movimientos_inventario ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en movimientos_inventario" ON public.movimientos_inventario;
CREATE POLICY "Permitir todo en movimientos_inventario" ON public.movimientos_inventario FOR ALL USING (true) WITH CHECK (true);

-- COMPRAS
ALTER TABLE public.compras ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en compras" ON public.compras;
CREATE POLICY "Permitir todo en compras" ON public.compras FOR ALL USING (true) WITH CHECK (true);

-- DETALLE COMPRAS
ALTER TABLE public.detalle_compras ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en detalle_compras" ON public.detalle_compras;
CREATE POLICY "Permitir todo en detalle_compras" ON public.detalle_compras FOR ALL USING (true) WITH CHECK (true);

-- USUARIOS
ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en usuarios" ON public.usuarios;
CREATE POLICY "Permitir todo en usuarios" ON public.usuarios FOR ALL USING (true) WITH CHECK (true);

-- CAJA
ALTER TABLE public.caja ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en caja" ON public.caja;
CREATE POLICY "Permitir todo en caja" ON public.caja FOR ALL USING (true) WITH CHECK (true);

-- COTIZACIONES
ALTER TABLE public.cotizaciones ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Permitir todo en cotizaciones" ON public.cotizaciones;
CREATE POLICY "Permitir todo en cotizaciones" ON public.cotizaciones FOR ALL USING (true) WITH CHECK (true);

-- ============================================================================
-- TABLA Y POLÍTICAS PARA ABONOS DE CLIENTES (CxC)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.pagos_clientes (
  id_pago bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_cliente bigint NOT NULL,
  id_venta bigint,
  numero_factura character varying,
  monto_usd numeric NOT NULL DEFAULT 0.00,
  monto_bs numeric NOT NULL DEFAULT 0.00,
  tasa_cambio numeric NOT NULL DEFAULT 1.00,
  metodo_pago character varying NOT NULL,
  referencia character varying,
  notas text,
  cajero character varying,
  created_at timestamp with time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pagos_clientes_pkey PRIMARY KEY (id_pago),
  CONSTRAINT pagos_clientes_id_cliente_fkey FOREIGN KEY (id_cliente) REFERENCES public.clientes(id_cliente)
);

ALTER TABLE public.pagos_clientes ADD COLUMN IF NOT EXISTS id_venta bigint;
ALTER TABLE public.pagos_clientes ADD COLUMN IF NOT EXISTS numero_factura character varying;

ALTER TABLE public.pagos_clientes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Permitir todo en pagos_clientes" ON public.pagos_clientes;
CREATE POLICY "Permitir todo en pagos_clientes" ON public.pagos_clientes FOR ALL USING (true) WITH CHECK (true);