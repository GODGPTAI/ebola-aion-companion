import 'package:flutter/material.dart';

class EbolaHealthReport extends StatelessWidget {
  const EbolaHealthReport({super.key, required this.values});
  final Map<String, num> values;
  static const metrics = <String,String>{
    'Heart rate':'bpm', 'Systolic BP estimate':'mmHg', 'Diastolic BP estimate':'mmHg',
    'HRV SDNN':'ms', 'HRV lnRMSSD':'SDK index', 'Breathing rate':'/min',
    'Stress index':'score', 'Parasympathetic activity':'%', 'Cardiac workload':'mmHg/s',
    'Pulse pressure estimate':'mmHg', 'Wellness score':'score', 'Estimated age':'years',
    'Vascular age':'years', 'Cardiovascular risk':'%', 'Coronary disease risk':'%',
    'Stroke risk':'%', 'Heart failure risk':'%', 'Peripheral vascular risk':'%',
    'Coronary death risk':'%', 'Cardiovascular event risk':'%', 'Hypertension risk':'%',
    'Type 2 diabetes risk':'%', 'Fatty liver risk':'category', 'Estimated BMI':'kg/m²',
    'Body fat':'%', 'Waist-to-height ratio':'ratio', 'Body roundness index':'score',
    'Body shape index':'score', 'Basal metabolic rate':'kcal/day', 'Daily energy expenditure':'kcal/day',
  };
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('EBOLA HEALTH AI • 30 INDICATORS', style: TextStyle(color: Color(0xffc90030), fontWeight: FontWeight.bold, fontSize: 19)),
    Text('${values.length} available readings • ${metrics.length} indicator slots'),
    const Text('Screening estimates, not a diagnosis. Missing values are not measured. Risk models require separate validated inputs.'),
    const SizedBox(height: 10),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.45, mainAxisSpacing: 8, crossAxisSpacing: 8,
      children: [for (final m in metrics.entries) Container(
        padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: const Color(0xfffff5f6), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xffe9b8c2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(m.key, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 4),
          Text(values[m.key]?.toStringAsFixed(1) ?? '—', style: const TextStyle(color: Color(0xffc90030), fontSize: 23, fontWeight: FontWeight.bold)),
          Text(values.containsKey(m.key) ? m.value : 'Not measured', style: const TextStyle(fontSize: 11)),
        ]),
      )]),
    const Text('Type 1 diabetes and heart attack cannot be diagnosed by this scan. Seek emergency care for chest pain, severe breathlessness or fainting.'),
    const Text('Supported final readings can be saved privately only with explicit consent. Other displayed SDK readings remain on this screen.'),
  ]);
}
