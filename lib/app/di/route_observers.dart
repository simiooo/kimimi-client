import 'package:flutter/widgets.dart';

/// 全局根导航 RouteObserver：让仍在导航栈中的页面在重新浮到栈顶（didPopNext）时刷新数据。
final appRouteObserver = RouteObserver<ModalRoute<dynamic>>();
